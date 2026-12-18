extends RefCounted

# One vector vocabulary for the flat and spatial surfaces. Keep text on every
# action so the icon is never the only way to discover a command.
const PATHS={
	"Picture":"M2 4H22V20H2ZM3 17L9 11 14 16 17 13 21 17M17 8A1 1 0 1 1 15 8A1 1 0 1 1 17 8",
	"Left":"M15 4L7 12 15 20",
	"Right":"M9 4L17 12 9 20",
	"Downloads":"M12 3V15M6 10L12 16 18 10M3 16V21H21V16",
	"Local files":"M2 6H9L11 8H22V20H2Z",
	"Home":"M3 10L12 3 21 10V21H15V14H9V21H3Z",
	"Favorites":"M12 21L4 13C-2 6 7 0 12 7C17 0 26 6 20 13Z",
	"Search":"M17 17L22 22M18 10A8 8 0 1 1 2 10A8 8 0 1 1 18 10",
	"Settings":"M3 6H7M11 6H21M3 18H13M17 18H21M11 6A2 2 0 1 1 7 6A2 2 0 1 1 11 6M17 18A2 2 0 1 1 13 18A2 2 0 1 1 17 18",
	"Live TV":"M2 5H22V18H2ZM8 22H16M10 9L15 12 10 15Z",
	"Shelf":"M3 3V19H21M7 5V15M11 5V15M15 6L20 15",
	"SyncPlay":"M4 8A9 9 0 0 1 20 7L21 4M21 8H16M20 16A9 9 0 0 1 4 17L3 20M3 16H8M10 9L15 12 10 15Z",
	"Download":"M12 2V15M6 10L12 16 18 10M3 16V21H21V16",
	"Offline media":"M3 4H21V20H3ZM12 7V16M8 12L12 16 16 12",
	"Studio":"M3 6Q12 3 21 6L22 16Q22 21 15 17L12 15 9 17Q2 21 2 16ZM6 11H9M15 11H18",
	"Audio":"M3 9H7L12 5V19L7 15H3ZM16 8Q20 12 16 16M19 5Q26 12 19 19",
	"Subtitles":"M2 5H22V19H2ZM6 11H11M15 11H18M6 15H8M12 15H18",
	"Play":"M6 3L21 12 6 21Z",
	"Pause":"M8 4V20M16 4V20",
	"Previous":"M5 4V20M19 4L8 12 19 20Z",
	"Next":"M19 4V20M5 4L16 12 5 20Z",
	"Save":"M5 3H19V21L12 16 5 21Z",
	"Ceiling":"M3 7V4H21V7M12 22V9M7 14L12 9 17 14",
	"Follow":"M4 16A10 10 0 0 1 17 4L21 7M21 2V8H15M5 20L18 13",
	"Recenter":"M12 2V7M12 17V22M2 12H7M17 12H22M20 12A8 8 0 1 1 4 12A8 8 0 1 1 20 12",
	"Community":"M2 19L9 7 13 13 16 9 22 19ZM18 5A2 2 0 1 1 14 5A2 2 0 1 1 18 5",
	"Private":"M10 7A3 3 0 1 1 4 7A3 3 0 1 1 10 7M2 20V17Q7 10 12 17V20M15 5Q22 7 15 11M16 14Q22 14 22 20",
	"Sleep":"M20 16A10 10 0 0 1 8 3A10 10 0 1 0 20 16Z",
	"Passthrough":"M2 12Q12 -1 22 12Q12 25 2 12M16 12A4 4 0 1 1 8 12A4 4 0 1 1 16 12",
	"Visualizer":"M3 10V14M8 5V19M13 2V22M18 6V18M22 11V13"
}
static var cache={}
static func get_icon(key):
	if !PATHS.has(key):return null
	if !cache.has(key):
		var img=Image.new()
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24"><path fill="none" stroke="white" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="'+PATHS[key]+'"/></svg>'
		if img.load_svg_from_string(svg)!=OK:return null
		cache[key]=ImageTexture.create_from_image(img)
	return cache[key]
