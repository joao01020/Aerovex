extends SceneTree

const FinanceService = preload("res://scripts/finance/finance_service.gd")
const Adapter = preload("res://scripts/core/persistence/adapters/finance_save_adapter.gd")
const Currency = preload("res://scripts/finance/currency.gd")
const Market = preload("res://scripts/finance/market_service.gd")

var passed := 0
var failed := 0
var notifications := 0
var blocked_conversions := 0
var blocked_ticks := 0


func _initialize() -> void:
    call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", label)
    else:
        failed += 1
        printerr("[FAIL] ", label)


func run_tests() -> void:
    var finance := FinanceService.new()
    root.add_child(finance)
    var adapter := Adapter.new(finance)

    var initial := adapter.export_save_state()
    check(adapter.validate_save_state(initial), "Initial economy valid")
    check(finance.reward_mission("test_contract", 184000, "Test mission"), "Reward deposited")

    finance.conversion_completed.connect(func(_info: Dictionary) -> void:
        if adapter.export_save_state().is_empty():
            blocked_conversions += 1
    )
    var conversion := finance.convert_btc_to_brl("first_exchange", 92000)
    check(not conversion.is_empty(), "Conversion completed")
    check(blocked_conversions == 1, "Cannot capture in conversion callback")
    if conversion.is_empty():
        finance.free()
        quit(1)
        return

    check(finance.bank_wallet.withdraw("purchase:part", 1234, "Replacement part"), "Bank purchase")
    finance.market.price_changed.connect(func(_old: int, _new: int) -> void:
        if adapter.export_save_state().is_empty():
            blocked_ticks += 1
    )
    check(finance.advance_market_time(1275.5) == 2, "Market advances two intervals")
    check(blocked_ticks > 0, "Cannot capture during market update")
    check(finance.get_market_update_count() == 2, "Market update count")
    check(is_equal_approx(finance.market_clock.get_remaining_seconds(), 524.5), "Exact clock remainder")

    var expected := adapter.export_save_state()
    check(adapter.validate_save_state(expected), "Complete financial snapshot valid")

    var independent := adapter.export_save_state()
    independent["btc"]["transactions"][0]["amount"] = 1
    independent["market"]["history"][0] = 1
    independent["conversions"][0]["id"] = "changed"
    check(adapter.export_save_state() == expected, "Export cannot mutate live finance")

    var clone := FinanceService.new()
    root.add_child(clone)
    var clone_adapter := Adapter.new(clone)
    var btc_wallet := clone.wallet
    var bank_wallet := clone.bank_wallet
    var market := clone.market
    var clock := clone.market_clock

    clone.payment_received.connect(func(_id: String, _amount: int) -> void: notifications += 1)
    clone.conversion_completed.connect(func(_info: Dictionary) -> void: notifications += 1)
    clone.wallet.changed.connect(func() -> void: notifications += 1)
    clone.bank_wallet.changed.connect(func() -> void: notifications += 1)
    clone.market.price_changed.connect(func(_a: int, _b: int) -> void: notifications += 1)
    clone.exchange_rate_changed.connect(func(_a: int, _b: int) -> void: notifications += 1)

    check(clone_adapter.restore_save_state(expected), "Restore complete finance")
    check(clone_adapter.export_save_state() == expected, "Round trip exact snapshot")
    check(clone.wallet == btc_wallet and clone.bank_wallet == bank_wallet and clone.market == market and clone.market_clock == clock, "Live object identities retained")
    check(notifications == 0, "Restore emits no transaction or reward notifications")
    check(clone.has_received_reward("test_contract"), "Prior mission reward retained")
    check(not clone.reward_mission("test_contract", 184000, "Duplicate"), "Duplicate reward blocked")
    check(clone.convert_btc_to_brl("first_exchange", 10000).is_empty(), "Duplicate conversion blocked")
    check(clone.bank_wallet.has_transaction("purchase:part"), "Purchase ID retained")

    var damaged := expected.duplicate(true)
    damaged["btc"]["balance"] += 1
    reject(clone_adapter, damaged, expected, "Reject incorrect BTC balance")
    damaged = expected.duplicate(true)
    damaged["bank"]["transactions"][0]["type"] = 99
    reject(clone_adapter, damaged, expected, "Reject invalid transaction type")
    damaged = expected.duplicate(true)
    damaged["btc"]["transactions"][1]["id"] = damaged["btc"]["transactions"][0]["id"]
    reject(clone_adapter, damaged, expected, "Reject duplicate transaction ID")
    damaged = expected.duplicate(true)
    damaged["btc"]["transactions"][0]["amount"] = 184000.0
    reject(clone_adapter, damaged, expected, "Reject float monetary amounts")
    damaged = expected.duplicate(true)
    damaged["btc"]["transactions"][1]["amount"] = Currency.MAX_INT
    reject(clone_adapter, damaged, expected, "Reject debit exceeding available balance")
    damaged = expected.duplicate(true)
    damaged["bank"]["transactions"].append({"id": "overflow", "description": "Overflow", "amount": Currency.MAX_INT, "type": 0, "balance_after": Currency.MAX_INT})
    reject(clone_adapter, damaged, expected, "Reject credit overflow")
    damaged = expected.duplicate(true)
    damaged["conversions"].clear()
    reject(clone_adapter, damaged, expected, "Reject orphan exchange transactions")
    damaged = expected.duplicate(true)
    damaged["conversions"][0]["fee_cents"] += 1
    reject(clone_adapter, damaged, expected, "Reject incorrect conversion fee")
    damaged = expected.duplicate(true)
    damaged["conversions"][0]["bank_balance_after"] += 1
    reject(clone_adapter, damaged, expected, "Reject inconsistent cross-ledger balance")
    damaged = expected.duplicate(true)
    damaged["market"]["history"][-1] += 1
    reject(clone_adapter, damaged, expected, "Reject incorrect market price")
    damaged = expected.duplicate(true)
    damaged["market"]["rng_state"] = str(damaged["market"]["rng_state"])
    reject(clone_adapter, damaged, expected, "Reject invalid RNG state type")
    damaged = expected.duplicate(true)
    damaged["clock"]["accumulated_seconds"] = 600.0
    reject(clone_adapter, damaged, expected, "Reject invalid market clock")
    damaged = expected.duplicate(true)
    damaged["clock"]["accumulated_seconds"] = INF
    reject(clone_adapter, damaged, expected, "Reject nonfinite market clock")

    clone.wallet.begin_batch()
    check(clone_adapter.export_save_state().is_empty(), "Capture blocked during wallet batch")
    check(not clone_adapter.restore_save_state(expected), "Restore blocked during wallet batch")
    clone.wallet.end_batch()
    check(clone_adapter.export_save_state() == expected, "State unchanged after blocked operations")

    finance.advance_market_time(12000.25)
    clone.advance_market_time(12000.25)
    check(clone_adapter.export_save_state() == adapter.export_save_state(), "Deterministic future market and clock")
    check(clone.market.get_history().size() <= Market.HISTORY_LIMIT, "History bound preserved")

    # Check full-width monetary values separately, without overflowing a conversion.
    var wealthy := FinanceService.new()
    root.add_child(wealthy)
    var wealthy_adapter := Adapter.new(wealthy)
    check(wealthy.wallet.deposit("large", Currency.MAX_INT, "Large credit"), "Maximum int64 wallet balance")
    var wealthy_snapshot := wealthy_adapter.export_save_state()
    check(wealthy_adapter.validate_save_state(wealthy_snapshot), "Validate maximum int64")
    check(clone_adapter.restore_save_state(wealthy_snapshot), "Restore maximum int64")
    check(clone.get_balance() == Currency.MAX_INT, "Maximum int64 preserved exactly")
    check(not clone.wallet.deposit("overflow", 1, "Overflow"), "Overflow protection remains active")

    run_manager_integration(adapter, clone_adapter)
    finance.free()
    clone.free()
    wealthy.free()

    print("===== FINANCE PERSISTENCE TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    quit(0 if failed == 0 else 1)


func reject(adapter: Adapter, damaged: Dictionary, expected: Dictionary, label: String) -> void:
    check(not adapter.validate_save_state(damaged), label)
    check(not adapter.restore_save_state(damaged) and adapter.export_save_state() == expected, label + " without mutation")


func run_manager_integration(source: Adapter, destination: Adapter) -> void:
    # The real project has this manager; isolated source fixtures may omit it.
    var path := "res://scripts/core/persistence/save_manager.gd"
    if not ResourceLoader.exists(path):
        print("[FIXTURE] SaveManager unavailable; disk integration not run")
        return

    var manager_script: Script = load(path)
    if manager_script == null:
        check(false, "Load actual SaveManager")
        return

    var manager = manager_script.new()
    root.add_child(manager)
    var directory := "user://finance_persistence_test_" + str(Time.get_ticks_usec())
    check(manager.configure_directory(directory), "Configure isolated save directory")
    var registered: bool = manager.register_system("finance", source, 20)
    check(registered, "Register finance adapter")
    if not registered:
        manager.free()
        return

    check(source.finance.bank_wallet.deposit(
        "large:disk",
        Currency.MAX_INT - source.finance.get_bank_balance(),
        "Full width disk test"
    ), "Prepare maximum int64 for disk round trip")
    var expected := source.export_save_state()
    var saved: bool = manager.save_game()
    check(saved, "Save actual finance to disk")
    if saved:
        source.finance.wallet.begin_batch()
        check(not manager.save_game(), "Registry rejects capture while finance is unstable")
        source.finance.wallet.end_batch()
        check(manager.unregister_system("finance"), "Unregister source finance")
        check(manager.register_system("finance", destination, 20), "Register second finance")
        check(manager.load_game(), "Load actual finance from disk")
        check(destination.export_save_state() == expected, "Disk restores exact monetary and RNG state")
        check(destination.finance.get_bank_balance() == Currency.MAX_INT, "Disk preserves maximum int64")

    manager.free()
