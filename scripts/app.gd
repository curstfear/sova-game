class_name App extends VBoxContainer
# Основа всех программ
var os: Desktop
var win: OSWindow
func setup() -> void: pass
func open(_arg: Variant) -> void: pass
func shown() -> void: pass
func hidden() -> void: pass
func _enter_tree() -> void:
	add_theme_constant_override("separation", 8)
func mobj() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.selection_enabled = true
	r.focus_mode = Control.FOCUS_NONE
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	return r
