extends RefCounted

enum Type {
    CREDIT,
    DEBIT
}

var transaction_id: String
var description: String
var amount: int
var type: Type
var balance_after: int


func _init(
    id: String,
    label: String,
    value: int,
    transaction_type: Type,
    resulting_balance: int
) -> void:
    transaction_id = id
    description = label
    amount = value
    type = transaction_type
    balance_after = resulting_balance


func get_information() -> Dictionary:
    return {
        "id": transaction_id,
        "description": description,
        "amount": amount,
        "type": type,
        "balance_after": balance_after
    }
