extends Control

const PALETTES={
	"Dark":["101116","20222b","00a4dc","f7f8fc","acb1c3","aa5cc3"],
	"Midnight":["060e1f","13233f","36bdfa","eef7ff","9db4d6","745ee5"],
	"Purple":["181020","30213f","b773ec","fff8ff","c9b6de","768eff"],
	"Black":["000000","191919","00a4dc","ffffff","bbbbbb","aa5cc3"],
	"Light":["eef2f7","ffffff","0078a8","141927","526079","9438bd"]
}
var bg:Color
var surface:Color
var accent:Color
var ink:Color
var muted:Color
var violet:Color
var api
var page
var body
var scroller
var keyboard
var field
var shift=false
var vr=false
var generation=0
var bold=FontVariation.new()
var notice
var scroll_position=Vector2.ZERO

func palette(name):
	var p=PALETTES[name]
	bg=Color(p[0])
	surface=Color(p[1])
	accent=Color(p[2])
	ink=Color(p[3])
	muted=Color(p[4])
	violet=Color(p[5])

func init_ui():
	size=Vector2(1600,900)
	theme=Theme.new()
	theme.default_font=preload("res://Inter.ttf")
	theme.default_font_size=23
	bold.base_font=theme.default_font
	bold.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("weight"):680}
	palette(api.settings.get_value("app","theme","Dark"))

func put(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	node.mouse_filter=MOUSE_FILTER_IGNORE
	return node

func style(color,radius=12,edge=Color.TRANSPARENT,thickness=0):
	var s=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(thickness)
	s.border_color=edge
	return s

func box(parent,x,y,w,h,color,radius=0):
	var node=put(parent,Panel.new(),x,y,w,h)
	node.add_theme_stylebox_override("panel",style(color,radius))
	return node

func label(parent,caption,x,y,w,h,px=23,color=ink,strong=false,wrap=false):
	var node=put(parent,Label.new(),x,y,w,h)
	node.add_theme_font_size_override("font_size",px)
	if strong: node.add_theme_font_override("font",bold)
	node.add_theme_color_override("font_color",color)
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	node.clip_text=true
	node.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if wrap:
		node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		node.max_lines_visible=maxi(1,int(h/(px*1.35)))
	node.text=str(caption)
	return node

func pic(parent,x,y,w,h,fit=false):
	var t=put(parent,TextureRect.new(),x,y,w,h)
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return t

func logo(parent,x,y,s):
	var t=pic(parent,x,y,s,s,true)
	t.texture=preload("res://mark.svg")

func button(parent,caption,x,y,w,h,action,primary=false,flat=false,px=22):
	var b=put(parent,Button.new(),x,y,w,h)
	b.mouse_filter=MOUSE_FILTER_STOP
	b.text=caption
	b.clip_text=true
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_font_override("font",bold)
	var fg=(Color.WHITE if accent.get_luminance()<0.28 else Color("071420")) if primary else ink
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(state,fg)
	var normal=accent if primary else (Color.TRANSPARENT if flat else surface)
	b.add_theme_stylebox_override("normal",style(normal,13))
	b.add_theme_stylebox_override("hover",style(accent.lightened(0.14) if primary else surface.lerp(accent,0.3),13,accent,2))
	b.add_theme_stylebox_override("pressed",style(accent.darkened(0.2),13))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,13,accent,3))
	b.pressed.connect(action)
	return b

func edit(parent,hint,value,x,y,w,secret=false):
	var e=put(parent,LineEdit.new(),x,y,w,64)
	e.mouse_filter=MOUSE_FILTER_STOP
	e.placeholder_text=hint
	e.secret=secret
	e.virtual_keyboard_enabled=!vr
	e.text=value
	e.add_theme_color_override("font_color",ink)
	e.add_theme_color_override("font_placeholder_color",muted)
	e.add_theme_color_override("caret_color",accent)
	for state in ["normal","focus"]:
		var s=style(surface,12,accent if state=="focus" else Color(muted,0.22),2)
		s.content_margin_left=18
		e.add_theme_stylebox_override(state,s)
	if vr: e.focus_entered.connect(show_keys.bind(e))
	return e

func hide_keys():
	if is_instance_valid(keyboard): keyboard.queue_free()
	keyboard=null
	if page: page.position.y=0

func show_keys(e):
	hide_keys()
	field=e
	page.position.y=-maxf(0,e.global_position.y-421)
	keyboard=box(self,0,507,1600,393,bg)
	var rows=["1234567890-=","qwertyuiop[]","asdfghjkl;'/","zxcvbnm.,:~\\"]
	if shift: rows=["!@#$%^&*()_+","QWERTYUIOP{}","ASDFGHJKL:\"?","ZXCVBNM<>|\u0060~"]
	for i in rows.size():
		for j in rows[i].length():
			var ch=rows[i][j]
			button(keyboard,ch,166+j*106,14+i*74,98,66,type_key.bind(ch)).focus_mode=FOCUS_NONE
	for i in 4:
		var key=["Shift","Space","Delete","Done"][i]
		button(keyboard,key,166+i*318,310,310,66,type_key.bind(key),i==3).focus_mode=FOCUS_NONE

func type_key(ch):
	match ch:
		"Shift":
			shift=!shift
			show_keys(field)
		"Space": field.insert_text_at_caret(" ")
		"Delete": field.delete_char_at_caret()
		"Done":
			field.release_focus()
			hide_keys()
		_: field.insert_text_at_caret(ch)

func reset():
	generation+=1
	hide_keys()
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	page=box(self,0,0,1600,900,bg)
	body=page
	scroller=null
	scroll_position=Vector2.ZERO

func scroll_area(top):
	scroller=put(page,ScrollContainer.new(),0,top,1600,900-top)
	scroller.mouse_filter=MOUSE_FILTER_STOP
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body=Control.new()
	body.custom_minimum_size=Vector2(1580,900-top)
	scroller.add_child(body)

func scroll_by(amount):
	if is_instance_valid(scroller) and abs(amount.y)>1:
		scroll_position.y=clampf(scroll_position.y+amount.y,0,maxf(0,body.size.y-scroller.size.y))
		scroller.scroll_vertical=int(scroll_position.y)

func toast(message):
	if is_instance_valid(notice): notice.queue_free()
	var n=box(self,310,798,980,74,surface.lerp(bg,0.1),16)
	notice=n
	label(n,message,14,0,952,74,22,ink,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	await get_tree().create_timer(3).timeout
	if is_instance_valid(n): n.queue_free()

func duration(seconds):
	var s=int(maxf(0,seconds))
	if s>=3600: return "%d:%02d:%02d"%[s/3600,(s/60)%60,s%60]
	return "%d:%02d"%[s/60,s%60]
