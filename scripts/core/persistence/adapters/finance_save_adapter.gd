extends RefCounted
## Serializes the existing FinanceService without replacing live wallets,
## replaying rewards, generating notifications or advancing the market.

const FinanceService = preload("res://scripts/finance/finance_service.gd")
const Transaction = preload("res://scripts/finance/transaction.gd")
const Currency = preload("res://scripts/finance/currency.gd")
const Market = preload("res://scripts/finance/market_service.gd")
const Clock = preload("res://scripts/finance/market_clock.gd")
const Wallet = preload("res://scripts/finance/wallet.gd")

var finance: FinanceService


func _init(service: FinanceService) -> void:
    finance = service


func is_stable() -> bool:
    return (
        is_instance_valid(finance)
        and is_instance_valid(finance.wallet)
        and is_instance_valid(finance.bank_wallet)
        and is_instance_valid(finance.market)
        and is_instance_valid(finance.market_clock)
        and is_instance_valid(finance.exchange)
        and finance.market_clock._market == finance.market
        and not finance._conversion_in_progress
        and not finance.wallet.is_batch_active()
        and not finance.bank_wallet.is_batch_active()
        and finance.wallet._pending_notifications.is_empty()
        and finance.bank_wallet._pending_notifications.is_empty()
        and not finance.market_clock._save_advance_busy
    )


func export_save_state() -> Dictionary:
    if not is_stable():
        return {}

    return {
        "btc": export_wallet(finance.wallet),
        "bank": export_wallet(finance.bank_wallet),
        "market": {
            "price": finance.market.get_price(),
            "previous_price": finance.market.get_previous_price(),
            "history": finance.market.get_history(),
            "rng_seed": finance.market._rng.seed,
            "rng_state": finance.market._rng.state
        },
        "clock": {
            "accumulated_seconds": finance.market_clock._accumulated_seconds,
            "total_updates": finance.market_clock.get_total_updates()
        },
        "conversions": finance.get_conversion_history()
    }


func export_wallet(wallet: Wallet) -> Dictionary:
    return {
        "balance": wallet.get_balance(),
        "transactions": wallet.get_transactions()
    }


func validate_save_state(data: Dictionary) -> bool:
    if not is_stable() or data.size() != 5:
        return false

    for key in ["btc", "bank", "market", "clock"]:
        if not data.get(key) is Dictionary:
            return false

    if not data.get("conversions") is Array:
        return false

    return (
        validate_wallet(data["btc"])
        and validate_wallet(data["bank"])
        and validate_market(data["market"])
        and validate_clock(data["clock"])
        and validate_conversions(data)
    )


func validate_wallet(data: Dictionary) -> bool:
    if data.size() != 2 or not data.get("balance") is int:
        return false

    if data["balance"] < 0 or not data.get("transactions") is Array:
        return false

    var balance: int = 0
    var seen: Dictionary = {}

    for row in data["transactions"]:
        if not row is Dictionary or row.size() != 5:
            return false

        if not row.get("id") is String or not row.get("description") is String:
            return false

        var id: String = row["id"]
        var description: String = row["description"]

        if id.strip_edges().is_empty() or description.strip_edges().is_empty() or seen.has(id):
            return false

        for field in ["amount", "type", "balance_after"]:
            if not row.get(field) is int:
                return false

        var amount: int = row["amount"]

        if amount <= 0:
            return false

        match row["type"]:
            Transaction.Type.CREDIT:
                if amount > Currency.MAX_INT - balance:
                    return false
                balance += amount
            Transaction.Type.DEBIT:
                if amount > balance:
                    return false
                balance -= amount
            _:
                return false

        if row["balance_after"] != balance:
            return false

        seen[id] = true

    return balance == data["balance"]


func validate_market(data: Dictionary) -> bool:
    if data.size() != 5:
        return false

    for field in ["price", "previous_price", "rng_seed", "rng_state"]:
        if not data.get(field) is int:
            return false

    if not data.get("history") is Array:
        return false

    var history: Array = data["history"]

    if history.size() < Market.INITIAL_HISTORY_INTERVALS + 1 or history.size() > Market.HISTORY_LIMIT:
        return false

    for price in history:
        if not price is int or price < Market.MIN_PRICE or price > Market.MAX_PRICE:
            return false

    return data["price"] == history[-1] and data["previous_price"] == history[-2]


func validate_clock(data: Dictionary) -> bool:
    if data.size() != 2 or not data.get("accumulated_seconds") is float:
        return false

    if not data.get("total_updates") is int or data["total_updates"] < 0:
        return false

    var accumulated: float = data["accumulated_seconds"]

    return is_finite(accumulated) and accumulated >= 0.0 and accumulated < Clock.UPDATE_INTERVAL


func validate_conversions(data: Dictionary) -> bool:
    var btc: Dictionary = {}
    var bank: Dictionary = {}
    var btc_order: Array[String] = []
    var bank_order: Array[String] = []
    var conversion_order: Array[String] = []

    for row in data["btc"]["transactions"]:
        var id: String = row["id"]
        if id.begins_with("exchange:"):
            btc[id] = row
            btc_order.append(id)

    for row in data["bank"]["transactions"]:
        var id: String = row["id"]
        if id.begins_with("exchange:"):
            bank[id] = row
            bank_order.append(id)

    if btc.size() != data["conversions"].size() or bank.size() != data["conversions"].size():
        return false

    var seen: Dictionary = {}

    for conversion in data["conversions"]:
        if not conversion is Dictionary or conversion.size() != 9:
            return false

        if not conversion.get("id") is String:
            return false

        var id: String = conversion["id"]

        if id.strip_edges().is_empty() or seen.has(id):
            return false

        var transaction_id := "exchange:" + id

        if not btc.has(transaction_id) or not bank.has(transaction_id):
            return false

        for field in ["satoshis", "price_cents", "gross_cents", "fee_cents", "net_cents", "fee_bps", "btc_balance_after", "bank_balance_after"]:
            if not conversion.get(field) is int:
                return false

        if conversion["price_cents"] < Market.MIN_PRICE or conversion["price_cents"] > Market.MAX_PRICE:
            return false

        var quote := finance.exchange.create_quote(conversion["satoshis"], conversion["price_cents"])

        if quote.is_empty():
            return false

        for field in quote:
            if conversion[field] != quote[field]:
                return false

        var debit: Dictionary = btc[transaction_id]
        var credit: Dictionary = bank[transaction_id]

        if (
            debit["type"] != Transaction.Type.DEBIT
            or credit["type"] != Transaction.Type.CREDIT
            or debit["amount"] != conversion["satoshis"]
            or credit["amount"] != conversion["net_cents"]
            or debit["balance_after"] != conversion["btc_balance_after"]
            or credit["balance_after"] != conversion["bank_balance_after"]
        ):
            return false

        seen[id] = true
        conversion_order.append(transaction_id)

    return btc_order == conversion_order and bank_order == conversion_order


func restore_save_state(data: Dictionary) -> bool:
    # Validate all sections and cross-ledger links before mutating anything.
    # No signals, resource replacement, or awaits during this transaction.
    if not validate_save_state(data):
        return false

    restore_wallet(finance.wallet, data["btc"])
    restore_wallet(finance.bank_wallet, data["bank"])

    var market: Dictionary = data["market"]
    finance.market._price = market["price"]
    finance.market._previous_price = market["previous_price"]
    finance.market._history.assign(market["history"])
    finance.market._rng.seed = market["rng_seed"]
    finance.market._rng.state = market["rng_state"]

    finance.market_clock._accumulated_seconds = data["clock"]["accumulated_seconds"]
    finance.market_clock._total_updates = data["clock"]["total_updates"]

    finance._conversion_history.clear()
    finance._conversion_ids.clear()

    for conversion in data["conversions"]:
        finance._conversion_history.append(conversion.duplicate(true))
        finance._conversion_ids[conversion["id"]] = true

    return true


func restore_wallet(wallet: Wallet, data: Dictionary) -> void:
    var transactions: Array[Transaction] = []
    var ids: Dictionary = {}

    for row in data["transactions"]:
        var kind: Transaction.Type = (
            Transaction.Type.CREDIT
            if row["type"] == Transaction.Type.CREDIT
            else Transaction.Type.DEBIT
        )
        transactions.append(Transaction.new(
            row["id"], row["description"], row["amount"], kind, row["balance_after"]
        ))
        ids[row["id"]] = true

    # Preserve the Wallet instance and all existing signal connections.
    wallet._balance = data["balance"]
    wallet._transactions = transactions
    wallet._transaction_ids = ids
