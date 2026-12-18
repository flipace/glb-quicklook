import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.activate()
let guide = NSAlert()
guide.messageText = "GLB Quick Look"
guide.informativeText = """
Select a .glb file in Finder and press Space. Drag to orbit, scroll to zoom, and double-click to reset the camera.

Keep this app in Applications. If previews are missing, enable GLB Preview and GLB Thumbnail in System Settings under Quick Look extensions.
"""
guide.icon = NSImage(systemSymbolName: "cube", accessibilityDescription: nil)
guide.addButton(withTitle: "Done")
guide.runModal()
