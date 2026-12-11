extends Node

const Wallet = preload(
    "res://scripts/finance/wallet.gd"
)

signal payment_received(
    mission_id: String,
    amount: int
)

var wallet := Wallet.new()


func get_wallet() -> Wallet:
    return wallet


func get_balance() -> int:
    return wallet.get_balance()


func get_transactions() -> Array[Dictionary]:
    return wallet.get_transactions()


func reward_mission(
    mission_id: String,
    amount: int,
    title: String
) -> bool:
    if mission_id.strip_edges().is_empty():
        return false

    var transaction_id := "mission:" + mission_id

    if not wallet.deposit(
        transaction_id,
        amount,
        title
    ):
        return false

    payment_received.emit(mission_id, amount)

    print(
        "[Finance] Mission reward: $",
        amount,
        " | Balance: $",
        wallet.get_balance()
    )

    return true


func has_received_reward(mission_id: String) -> bool:
    return wallet.has_transaction(
        "mission:" + mission_id
    )
