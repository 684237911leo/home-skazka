class_name WorldSave
extends RefCounted
## Сохранение домашней карты в один файл (один слот на мир).
##
## Формат: "WBSV", версия (u32), длина данных (u32), SHA-256 данных (32 байта),
## данные = var_to_bytes({width, height, seed, cells_size, cells (zstd), player_pos}).
##
## Запись: новый файл пишется в <path>.tmp и проверяется чтением; прежний файл
## становится <path>.bak, затем .tmp переименовывается в <path>. Если приложение
## убили посередине, остаётся целый <path> или целый <path>.bak.

const VERSION := 1
const MAGIC := "WBSV"
const _HEADER := 4 + 4 + 4 + 32


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


## Сохранение сделано более новой версией игры: его нельзя ни читать, ни затирать.
static func is_newer(path: String) -> bool:
	return _version_of(path) > VERSION or _version_of(path + ".bak") > VERSION


static func save(path: String, w: WorldData, player_pos: Vector2) -> bool:
	if is_newer(path):
		return false
	var payload := var_to_bytes({
		"width": w.width,
		"height": w.height,
		"seed": w.seed,
		"cells_size": w.cells.size(),
		"cells": w.cells.compress(FileAccess.COMPRESSION_ZSTD),
		"player_pos": player_pos,
	})
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(VERSION)
	f.store_32(payload.size())
	f.store_buffer(_sha256(payload))
	f.store_buffer(payload)
	f.close()
	if _read(tmp).is_empty():
		return false
	var bak := path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		if DirAccess.rename_absolute(path, bak) != OK:
			return false
	return DirAccess.rename_absolute(tmp, path) == OK


## {world: WorldData, player_pos: Vector2} или {}, если открыть нечего.
## Испорченный или недописанный файл заменяется резервной копией.
static func load_world(path: String) -> Dictionary:
	if is_newer(path):
		return {}
	var d := _read(path)
	if d.is_empty():
		d = _read(path + ".bak")
	return d


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < _HEADER or bytes.slice(0, 4).get_string_from_ascii() != MAGIC:
		return {}
	if bytes.decode_u32(4) != VERSION:
		return {}
	var size := bytes.decode_u32(8)
	if bytes.size() != _HEADER + size:
		return {}
	var payload := bytes.slice(_HEADER)
	if _sha256(payload) != bytes.slice(12, _HEADER):
		return {}
	var data = bytes_to_var(payload)
	if not data is Dictionary:
		return {}
	for key in ["width", "height", "seed", "cells_size", "cells", "player_pos"]:
		if not data.has(key):
			return {}
	var w := WorldData.new(int(data["width"]), int(data["height"]), int(data["seed"]))
	var cells: PackedByteArray = (data["cells"] as PackedByteArray).decompress(int(data["cells_size"]), FileAccess.COMPRESSION_ZSTD)
	if cells.size() != w.width * w.height:
		return {}
	w.cells = cells
	return {"world": w, "player_pos": data["player_pos"]}


static func _version_of(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return 0
	if f.get_buffer(4).get_string_from_ascii() != MAGIC:
		return 0
	return f.get_32()


static func _sha256(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()
