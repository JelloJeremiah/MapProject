"""A Blender window of its own that Claude can work in through the MCP add-on (make.py live). Close only this one afterward."""
import bpy
def go(): bpy.ops.preferences.addon_enable(module='bl_ext.user_default.mcp'); print('LOOK', bpy.ops.blmcp.server_start(), flush=True)
bpy.app.timers.register(go, first_interval=3)
