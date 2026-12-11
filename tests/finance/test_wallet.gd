extends SceneTree

const Wallet = preload(
    "res://scripts/finance/wallet.gd"
)

const Transaction = preload(
    "res://scripts/finance/transaction.gd"
)

var passed: int = 0
var failed: int = 0


func check(condition: bool, description: String) -> void:
    if condition:
        passed += 1
        print("[PASS] ", description)
    else:
        failed += 1
        printerr("[FAIL] ", description)


func _initialize() -> void:
    var wallet := Wallet.new()

    check(
        wallet.get_balance() == 0,
        "Initial balance is zero"
    )

    check(
        wallet.get_transaction_count() == 0,
        "Initial history is empty"
    )

    check(
        wallet.deposit(
            "mission_001", 500, "Mission reward"
        ),
        "Mission reward accepted"
    )

    check(
        wallet.get_balance() == 500,
        "Reward updates balance"
    )

    check(
        not wallet.deposit(
            "mission_001", 500, "Duplicate reward"
        ),
        "Duplicate reward rejected"
    )

    check(
        wallet.get_balance() == 500,
        "Duplicate reward does not change balance"
    )

    check(
        not wallet.deposit("invalid_01", -100, "Invalid"),
        "Negative deposit rejected"
    )

    check(
        not wallet.deposit("invalid_02", 0, "Invalid"),
        "Zero deposit rejected"
    )

    check(
        not wallet.deposit("", 100, "Invalid"),
        "Empty transaction ID rejected"
    )

    check(
        not wallet.deposit("invalid_03", 100, ""),
        "Empty description rejected"
    )

    check(
        not wallet.can_afford(600),
        "Insufficient funds detected"
    )

    check(
        not wallet.withdraw(
            "purchase_001", 600, "Equipment"
        ),
        "Overdraft rejected"
    )

    check(
        wallet.withdraw(
            "purchase_002", 150, "Equipment"
        ),
        "Valid purchase accepted"
    )

    check(
        wallet.get_balance() == 350,
        "Purchase updates balance"
    )

    check(
        not wallet.withdraw(
            "purchase_002", 150, "Duplicate purchase"
        ),
        "Duplicate purchase rejected"
    )

    check(
        wallet.get_transaction_count() == 2,
        "Only successful transactions recorded"
    )

    var history := wallet.get_transactions()

    check(
        history.size() == 2,
        "Transaction history available"
    )

    check(
        history[0]["type"] == Transaction.Type.CREDIT,
        "Credit correctly classified"
    )

    check(
        history[1]["type"] == Transaction.Type.DEBIT,
        "Debit correctly classified"
    )

    check(
        history[1]["balance_after"] == 350,
        "Transaction records resulting balance"
    )

    history[0]["amount"] = 999999

    check(
        wallet.get_transactions()[0]["amount"] == 500,
        "History protected from external modification"
    )

    print("")
    print("===== WALLET TESTS =====")
    print("Passed: ", passed)
    print("Failed: ", failed)
    print("Total: ", passed + failed)

    quit(0 if failed == 0 else 1)
