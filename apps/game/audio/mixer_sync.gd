extends RefCounted
## Waits on the audio mixer's own clock, so the game can quit without leaking a sound it just stopped.
##
## Stopping or freeing an AudioStreamPlayer only marks its playback for removal. The mixer thread removes
## the playback on its next mix step, and the main thread then drops the last reference to the playback
## and its stream (AudioServer::_mix_step and _cleanup_lists, Godot 4.7.2). A game that quits before that
## mix step leaks both, and Godot reports them at exit ("Leaked instance: AudioStreamPlaybackWAV",
## "Resource still in use"). Counting frames proves nothing: a headless run can spin many frames between
## two mixes, because the dummy driver it uses mixes 4096 audio frames at a time, every 93 ms at 44.1 kHz
## (audio_driver_dummy.h). So this reads when the last mix callback started, from
## AudioServer.get_time_since_last_mix().
## scenes/main.gd's quit_cleanly waits with it; tests/opening_test.gd times its exit checks with it.

## Audio frames that mix callbacks starting after a catch_up call must finish: two of AudioServer's fixed
## 512-frame mix steps (buffer_size in audio_server.cpp, 4.7.2). When the call comes, at most 512 frames of an
## earlier step are left to hand out, so 1024 more include a whole step that began after the call. That
## step removes every playback stopped before the call. About 23 ms at 44.1 kHz.
const CATCH_UP_FRAMES := 1024
## Longest wait in real milliseconds. A suspended or missing output device can stop the mixer, and a
## game that quits with a leak warning beats one that will not close. About five of the dummy driver's
## 93 ms callbacks.
const TIMEOUT_MSEC := 500
## How much later, in microseconds, a reading of the last callback's start must be to count as a new
## callback. Each reading subtracts two clock reads taken microseconds apart, so it drifts by that much;
## real callbacks start at least 2.6 ms apart (128 frames at 48 kHz, a small hardware buffer).
const NEW_CALLBACK_USEC := 1000


## Returns once mix callbacks that started after this call have finished CATCH_UP_FRAMES, plus one frame
## so the main thread frees what the mixer let go. Stop or free the players first; a player freed with
## queue_free() stops only when that frame's deletions run, so await one tree.process_frame before calling.
## tree: the SceneTree whose frames to wait on. Returns true when the mixer caught up, or false when
## TIMEOUT_MSEC ran out first.
static func catch_up(tree: SceneTree) -> bool:
	var deadline := Time.get_ticks_msec() + TIMEOUT_MSEC
	# The newest callback may still be mixing; it has finished once the next one starts.
	var running := 0
	var finished := 0
	while finished < CATCH_UP_FRAMES:
		if not await next_callback(tree, deadline):
			return false
		finished += running
		running = _last_callback_frames()
	await tree.process_frame
	return true


## Returns once a mix callback has started after this call, so the next one is a whole callback period
## away. Checks once per frame of tree, so callbacks between two checks count as one. deadline is a
## Time.get_ticks_msec() value; returns false if it passes first, true otherwise.
static func next_callback(tree: SceneTree, deadline: int) -> bool:
	var started := _last_callback_start()
	while _last_callback_start() - started < NEW_CALLBACK_USEC:
		if Time.get_ticks_msec() >= deadline:
			return false
		await tree.process_frame
	return true


## When the last mix callback started, in Time.get_ticks_usec() microseconds.
static func _last_callback_start() -> int:
	return Time.get_ticks_usec() - roundi(AudioServer.get_time_since_last_mix() * 1_000_000.0)


## Audio frames the last mix callback asked for. AudioServer reports them only as the time from that
## callback's start to the next one it expects.
static func _last_callback_frames() -> int:
	return roundi((AudioServer.get_time_since_last_mix() + AudioServer.get_time_to_next_mix()) * AudioServer.get_mix_rate())
