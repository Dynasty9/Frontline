class_name ThinLine
extends RefCounted
## (view) Cord drawn so that it holds together from afar: see thin_line.gdshader.

const SHADER := preload("res://scripts/shaders/thin_line.gdshader")


## A cord's material. `own_light`: how much of its colour shows whatever the
## light on it (a flare's lines, lit by the charge below them).
static func material(colour: Color, own_light := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("colour", colour)
	m.set_shader_parameter("own_light", own_light)
	return m
