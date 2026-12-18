extends Control

const Upstream = preload("res://upstream.gd")
const PALETTES = Upstream.PALETTES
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
const Symbols=preload("res://symbols.gd")
var notice
var scroll_position=Vector2.ZERO

func palette(name):
	var p=PALETTES.get(name,PALETTES.Dark)
	bg=Color("0a0e17") if name=="Dark" else Color(p[0])
	surface=Color("171e2d") if name=="Dark" else Color(p[1])
	if bg==surface:surface=bg.lightened(0.1)
	accent=Color("32c4ff") if name=="Dark" else Color(p[2])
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

func wash(parent,x,y,w,h,start,end,vertical=false):
	var ramp=GradientTexture2D.new()
	ramp.gradient=Gradient.new()
	ramp.gradient.colors=PackedColorArray([start,end])
	ramp.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	var rect=pic(parent,x,y,w,h)
	rect.stretch_mode=TextureRect.STRETCH_SCALE
	rect.texture=ramp
	return rect

func decorate(b,key,px=24):
	b.icon=Symbols.get_icon(key)
	b.add_theme_constant_override("icon_max_width",px)
	b.add_theme_constant_override("h_separation",10)
	b.expand_icon=true
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT

	if b.has_theme_stylebox_override("normal"):
		var pad=maxf(6,(b.size.x-bold.get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x-px-10)*0.5)
		for state in ["normal","pressed","hover","focus"]:
			var skin=b.get_theme_stylebox(state)
			skin.content_margin_left=pad
			skin.content_margin_right=pad

func feedback(b,on):
	if !b.is_inside_tree() or b.disabled:return
	if b.has_meta("motion"):b.get_meta("motion").kill()
	b.pivot_offset=b.size*0.5
	var motion=b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	b.set_meta("motion",motion)
	motion.tween_property(b,"scale",Vector2.ONE*(1.022 if on else 1.0),0.11)

func button(parent,caption,x,y,w,h,action,primary=false,flat=false,px=22):
	var b=put(parent,Button.new(),x,y,w,h)
	b.mouse_filter=MOUSE_FILTER_STOP
	b.text=caption
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.clip_text=true
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_font_override("font",bold)
	var fg=(Color.WHITE if accent.get_luminance()<0.28 else Color("071420")) if primary else ink
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(state,fg)
	for state in ["icon_normal_color","icon_focus_color","icon_hover_color","icon_pressed_color"]:b.add_theme_color_override(state,fg)
	var icon=caption if caption!="VR studio" else "Studio"
	if Symbols.PATHS.has(icon) and w>bold.get_string_size(caption,0,-1,px).x+48:decorate(b,icon,mini(px,26))
	var normal=accent if primary else (Color.TRANSPARENT if flat else surface.lerp(ink,0.038))
	var base=style(normal,roundi(h/2) if caption!="" and h<=80 else 18,Color(ink,0.075),0 if flat or primary else 1)
	if !flat:
		base.shadow_color=Color(accent,0.19) if primary else Color(0,0,0,0.14)
		base.shadow_size=7 if primary else 0
		base.shadow_offset=Vector2(0,3)
	b.add_theme_stylebox_override("normal",base)
	b.add_theme_stylebox_override("hover",style(accent.lightened(0.14) if primary else surface.lerp(accent,0.19),base.corner_radius_top_left,accent,2))
	b.add_theme_stylebox_override("pressed",style(accent.darkened(0.2),base.corner_radius_top_left))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,base.corner_radius_top_left,accent,3))
	if w<1100:
		b.mouse_entered.connect(feedback.bind(b,true))
		b.mouse_exited.connect(feedback.bind(b,false))
	if b.icon:
		var pad=maxf(9.0,(w-bold.get_string_size(caption,0,-1,px).x-mini(px,26)-10)*0.5)
		for state in ["normal","pressed","hover","focus"]:
			var skin=b.get_theme_stylebox(state)
			skin.content_margin_left=pad
			skin.content_margin_right=pad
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
	wash(page,0,0,1600,745,Color(violet,0.065),Color(accent,0),true)
	body=page
	scroller=null
	scroll_position=Vector2.ZERO

func scroll_area(top):
	scroller=put(page,ScrollContainer.new(),0,top,1600,900-top)
	scroller.mouse_filter=MOUSE_FILTER_STOP
	scroller.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body=Control.new()
	body.custom_minimum_size=Vector2(1580,900-top)
	scroller.add_child(body)

func scroll_by(amount):
	if !is_instance_valid(scroller):return
	if abs(amount.x)>abs(amount.y) and abs(amount.x)>1:
		var node=get_viewport().gui_get_hovered_control()
		while node and node!=scroller:
			if node is ScrollContainer and node.horizontal_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED:
				node.scroll_horizontal+=roundi(amount.x)
				return
			node=node.get_parent()
	if abs(amount.y)>1:
		scroll_position.y=clampf(scroller.scroll_vertical+amount.y,0,maxf(0,body.size.y-scroller.size.y))
		scroller.scroll_vertical=int(scroll_position.y)

func toast(message):
	if is_instance_valid(notice): notice.queue_free()
	var n=box(self,310,798,980,74,surface.lerp(bg,0.1),16)
	notice=n
	label(n,message,14,0,952,74,22,ink,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	await get_tree().create_timer(3).timeout
	if is_instance_valid(n): n.queue_free()

func masthead():
	box(page,0,0,1600,96,bg)
	logo(page,56,20,52)
	label(page,"Jellyfin",123,16,137,62,36,ink,true)
	var tag=box(page,260,31,50,32,Color(accent,0.16),9)
	label(tag,"VR",0,0,50,32,18,accent if bg.get_luminance()<0.5 else ink,true).horizontal_alignment=1
	box(page,0,95,1600,1,Color(ink,0.08))

func tab(title,x,w,active,fn):
	var b=button(page,title,x,16,w,63,fn,false,true,22)
	b.add_theme_color_override("font_color",ink if active else muted)
	b.add_theme_color_override("icon_normal_color",accent if active else muted)
	if active:
		b.get_theme_stylebox("normal").bg_color=Color(accent,0.12)
		box(page,x+w/2-17,91,34,4,accent,2)
	return b

func round_button(parent,key,x,y,diameter,fn,solid=false):
	var b=button(parent,"",x,y,diameter,diameter,fn)
	var tint=Color.WHITE if solid else Color("162030e8")
	b.add_theme_stylebox_override("normal",style(tint,diameter/2,Color(1,1,1,0.13),1))
	b.add_theme_stylebox_override("hover",style(accent,diameter/2,Color.WHITE,2))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,diameter/2,accent,2))
	b.add_theme_stylebox_override("pressed",style(accent.darkened(0.2),diameter/2))
	var size=roundi(diameter*0.47)
	var symbol=pic(b,(diameter-size)/2,(diameter-size)/2,size,size,true)
	symbol.texture=Symbols.get_icon(key)
	symbol.modulate=Color("0d1421") if solid else Color.WHITE
	symbol.name="Glyph"
	b.accessibility_name=key
	return b

func duration(seconds):
	var s=int(maxf(0,seconds))
	if s>=3600: return "%d:%02d:%02d"%[s/3600,(s/60)%60,s%60]
	return "%d:%02d"%[s/60,s%60]
