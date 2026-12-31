extends SceneTree

var checks := 0
var failures := 0
var notifications := 0

func _initialize() -> void:
    call_deferred("run")

func check(condition: bool, label: String) -> void:
    checks += 1
    if condition:
        print("PASS: ", label)
    else:
        failures += 1
        push_error("FAIL: " + label)

func run() -> void:
    var service = root.get_node_or_null("DecisionService")
    check(service != null, "autoload registered")
    if service == null:
        quit(1)
        return
    service.reset()
    service.consequences_available.connect(func(): notifications += 1)
    check(service.get_metrics().values().all(func(v): return v == 0), "neutral start")
    check(not service.record_decision("x", "residence_a", "marina", "unknown", 0).success, "invalid action rejected")
    check(service.record_decision("a", "residence_a", "marina", "offer_assistance", 10).success, "help offered")
    check(service.get_metrics()["professional_reputation"] == 0, "offer not rewarded")
    check(service.resolve_outcome("a", "angry", 11).success, "resident angry")
    check(service.get_trust("marina") == -5 and service.get_trust("eduardo") == 0, "independent NPC trust")
    check(service.resolve_outcome("a", "angry", 12).duplicate and service.get_trust("marina") == -5, "outcome idempotent")
    check(not service.resolve_outcome("a", "accepted", 12).success, "cannot rewrite history")
    check(service.record_decision("b", "residence_a", "eduardo", "offer_assistance", 12).success, "second resident")
    check(service.resolve_outcome("b", "accepted", 13).success, "authorized offer accepted")
    check(service.get_metrics()["professional_reputation"] == 0, "no reputation until service completed")
    check(service.record_decision("c", "residence_a", "eduardo", "authorized_service", 14).success, "authorized service")
    check(service.resolve_outcome("c", "completed", 15).success, "service completed")
    check(service.get_metrics()["professional_reputation"] == 6 and service.get_metrics()["social_responsibility"] == 2, "earned professional progression")
    check(service.record_decision("d", "residence_a", "marina", "unauthorized_access", 16).success, "record unauthorized access")
    check(service.record_decision("e", "residence_a", "marina", "ignore", 17).success, "record noninterference")
    check(service.get_metrics()["criminal_exposure"] == 3, "ignoring does not erase past access")
    check(service.record_decision("f", "residence_a", "eduardo", "sell", 18).success, "record clandestine sale decision")
    check(service.resolve_outcome("f", "sold", 19).success, "sale outcome")
    var before: Dictionary = service.get_metrics()
    check(before["criminal_influence"] == 9 and before["criminal_dependency"] == 4, "clandestine progression")
    check(service.record_decision("f", "residence_a", "eduardo", "sell", 18).duplicate and service.get_metrics() == before, "duplicate action cannot farm metrics")
    check(not service.record_decision("f", "residence_a", "eduardo", "ignore", 20).success, "ID collision rejected")
    check(service.record_decision("g", "residence_a", "marina", "blackmail", 20).success, "record coercive narrative decision")
    check(service.resolve_outcome("g", "reported", 21).success, "resident complaint")
    var metrics: Dictionary = service.get_metrics()
    check(metrics["professional_reputation"] == 6 and metrics["criminal_exposure"] > before["criminal_exposure"] and metrics["psychological_pressure"] > 0, "paths coexist and carry history")
    check(not service.advance_to(0), "clock cannot reverse")
    check(service.get_due_consequences().is_empty() and notifications == 0, "events wait for world clock")
    check(service.advance_to(71) and service.get_due_consequences().size() == 1 and notifications == 1, "first resident event ready")
    check(service.advance_to(71) and notifications == 1, "no repeated notification")
    var event: Dictionary = service.get_due_consequences()[0]
    check(service.acknowledge_consequence(event["id"]) and not service.acknowledge_consequence(event["id"]), "event acknowledged once")
    var snapshot: Dictionary = service.export_state()
    var corrupt := snapshot.duplicate(true)
    corrupt["metrics"]["criminal_exposure"] = 999
    check(not service.import_state(corrupt) and service.get_metrics() == metrics, "invalid save rejected atomically")
    var json_state: Variant = JSON.parse_string(JSON.stringify(snapshot))
    service.reset()
    check(service.import_state(json_state) and service.get_metrics() == metrics and service.get_history().size() == 7, "JSON roundtrip")
    check(service.get_due_consequences().is_empty() and service.get_trust("eduardo") == 13, "acknowledged event stays removed")
    check(service.advance_to(2880 + 17), "advance multiple days")
    var due: Array = service.get_due_consequences()
    check(due.size() == 6 and due[-1]["kind"] == "case_followup", "all delayed events remain, sorted")
    service.reset()
    check(service.get_history().is_empty() and service.get_due_consequences().is_empty(), "new game reset")
    print("RESULT: ", checks - failures, "/", checks, " passed")
    quit(1 if failures else 0)
