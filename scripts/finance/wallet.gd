extends RefCounted

const Transaction = preload(
    "res://scripts/finance/transaction.gd"
)

signal changed
signal balance_changed(balance: int)
signal transaction_added(transaction: Dictionary)

var _balance: int = 0
var _transactions: Array[Transaction] = []
var _transaction_ids: Dictionary = {}
var _notifications_deferred: bool = false
var _pending_notifications: Array[Dictionary] = []



func get_balance() -> int:
    return _balance


func get_transaction_count() -> int:
    return _transactions.size()


func has_transaction(id: String) -> bool:
    return _transaction_ids.has(id)


func can_afford(amount: int) -> bool:
    return amount > 0 and _balance >= amount


func deposit(
    id: String,
    amount: int,
    description: String
) -> bool:
    if not is_valid_transaction(id, amount, description):
        return false

    if amount > 9223372036854775807 - _balance:
        return false

    _balance += amount

    record_transaction(
        id,
        amount,
        description,
        Transaction.Type.CREDIT
    )

    return true


func withdraw(
    id: String,
    amount: int,
    description: String
) -> bool:
    if not is_valid_transaction(id, amount, description):
        return false

    if not can_afford(amount):
        return false

    _balance -= amount

    record_transaction(
        id,
        amount,
        description,
        Transaction.Type.DEBIT
    )

    return true


func is_valid_transaction(
    id: String,
    amount: int,
    description: String
) -> bool:
    return (
        not id.strip_edges().is_empty()
        and not description.strip_edges().is_empty()
        and amount > 0
        and not has_transaction(id)
    )


func record_transaction(
    id: String,
    amount: int,
    description: String,
    type: Transaction.Type
) -> void:
    var transaction := Transaction.new(
        id,
        description,
        amount,
        type,
        _balance
    )

    _transactions.append(transaction)
    _transaction_ids[id] = true

    var information := transaction.get_information()

    if _notifications_deferred:
        _pending_notifications.append(information)
    else:
        emit_transaction_notifications(information)


func get_transactions() -> Array[Dictionary]:
    var result: Array[Dictionary] = []

    for transaction in _transactions:
        result.append(transaction.get_information())

    return result


func begin_batch() -> bool:
    if _notifications_deferred:
        return false

    _notifications_deferred = true
    return true


func is_batch_active() -> bool:
    return _notifications_deferred


func end_batch() -> void:
    if not _notifications_deferred:
        return

    _notifications_deferred = false

    var pending := _pending_notifications.duplicate()
    _pending_notifications.clear()

    for information in pending:
        emit_transaction_notifications(information)


func emit_transaction_notifications(
    information: Dictionary
) -> void:
    transaction_added.emit(information)
    balance_changed.emit(_balance)
    changed.emit()
