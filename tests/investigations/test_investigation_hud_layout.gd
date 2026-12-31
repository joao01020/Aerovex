extends SceneTree
const HUD = preload("res://scripts/ui/investigation_case_hud.gd")

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, description: String) -> bool:
    if not ok:
        printerr("FAIL: ", description)
        quit(1)
        return false
    print("PASS: ", description)
    return true

func _run() -> void:
    var view := SubViewport.new()
    view.size = Vector2i(1280, 720)
    root.add_child(view)
    var hud = HUD.new()
    view.add_child(hud)
    hud.configure(null)
    hud.card.show()
    hud.overlay.show()
    for dimensions in [Vector2i(1280, 720), Vector2i(1024, 600)]:
        view.size = dimensions
        for frame in range(8):
            await process_frame
        var rect: Rect2 = hud.card.get_global_rect()
        var screen := Rect2(Vector2.ZERO, Vector2(dimensions))
        if not _check(screen.encloses(rect), "card inside viewport %s: %s" % [dimensions, rect]): return
        if not _check(absf(rect.end.x - dimensions.x + 16.0) <= 1.0 and absf(rect.end.y - dimensions.y + 16.0) <= 1.0, "bottom-right margins"): return
        if not _check(rect.size.x <= 300.0 and rect.size.y <= 120.0, "compact card"): return
        for button in hud.option_buttons:
            var slot: MarginContainer = button.get_parent()
            var foreground: MarginContainer = slot.get_node("DecisionContent")
            var layout: HBoxContainer = foreground.get_child(0)
            if not _check(button.get_child_count() == 0 and foreground.z_index > button.z_index and foreground.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s separate foreground" % button.name): return
            var info: VBoxContainer = layout.get_child(1)
            var desc: Label = info.get_child(1)
            var choice_title: Label = info.get_child(0)
            var idx: int = hud.option_buttons.find(button)
            if not _check(choice_title.text == hud.OPTIONS[idx][1] and desc.text.replace("\n", " ") == hud.OPTIONS[idx][2], "%s title and description intact" % button.name): return
            if not _check(choice_title.is_visible_in_tree() and desc.is_visible_in_tree() and hud.option_marks[idx].is_visible_in_tree(), "%s all text nodes visible" % button.name): return
            var bounds: Rect2 = button.get_global_rect()
            var safe := bounds.grow(-4.0)
            if not _check(safe.encloses(desc.get_global_rect()), "%s description inside padded border" % button.name): return
            if not _check(bounds.encloses(info.get_global_rect()) and screen.encloses(bounds), "%s full row visible" % button.name): return
        if not _check(screen.encloses(hud.confirm_button.get_parent().get_global_rect()), "decision content fits viewport"): return
    for idx in range(hud.option_buttons.size()):
        hud.option_buttons[idx].pressed.emit()
        await process_frame
        if not _check(hud.selected_choice == str(hud.OPTIONS[idx][0]) and not hud.confirm_button.disabled, "selection %s" % idx): return
        for j in range(hud.option_marks.size()):
            if not _check(hud.option_marks[j].text == ("●" if j == idx else "○"), "single selected mark %s/%s" % [idx, j]): return
    hud.overlay.hide()
    hud.draft_label.text = "Decisão provisória selecionada."
    hud.draft_label.show()
    for frame in range(8):
        await process_frame
    if not _check(absf(hud.card.get_global_rect().end.y - view.size.y + 16.0) <= 1.0, "card grows upwards with draft"): return
    view.free()
    print("INVESTIGATION_HUD_VISIBILITY_OK")
    quit()
