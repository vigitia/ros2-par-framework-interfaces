# Claude Code usage documentation

This repository is generally developed with AI-assisted engineering: the maintainer designs
the architecture, Claude Code (an AI coding assistant) implements it, often building upon
existing work, and the maintainer reviews the result.
Every significant design decision is made by the maintainer, or together with the maintainer;
Claude Code might propose options but does not decide on its own.

This file logs every noteworthy change Claude Code made that alters behaviour.
Each entry records what changed and why; for larger changes, it also lists the alternatives
that were considered and why they were rejected.
The authorship of the code is also marked in the source:
- `Written by Claude Code` at the top of files written entirely by Claude Code.
- `Written with the help of Claude Code` on functions or lines it added or changed in
  human-written files.

## 2026-12-04: `Object` names the model and the prompt of a detection

### What changed
`Object.msg` has two new fields: `model_name`, the model file that produced the detection, and
`prompt`, what the model was prompted with (for a visual prompt the folder of example images),
empty for a model without a prompt.

### Why / alternatives
The object detector runs a second model next to its main one, YOLOE prompted with example images
of taught objects, and consumers need to tell its detections apart (e.g. a prompted detection is
less reliable than a trained one).
- One field with a fixed set of sources (`model` / `visual_prompt`): rejected, it says less than
  the model and prompt themselves, and a text prompt or another model would need new values.

## 2026-12-02: Pen tracking messages `PenEvent`, `PenEventList`

### What changed
New messages for the pen tracking node `tiptrack`, registered in `rosidl_generate_interfaces()`; no new
dependency. `PenEventList` holds all pen tips of one set of synchronized camera frames. Each `PenEvent` has a
tracking id, a state (`HOVER` or `DRAW`) and the fused position in projector pixels.

### Why / alternatives
The pen is fused in projector pixels because that is where the original TipTrack pairs the pen tips its
cameras see, and what a drawing app needs. Without a projection mapping the cameras can't be fused, so
`tiptrack` requires one per camera, as the original requires its calibration; it is an exception to the
framework's rule that a node which can run uncalibrated always publishes camera pixels.
- Per-camera observations (camera name, raw camera pixel, state, confidence) in every `PenEvent`, with a
  `has_projector_pixel` flag, so the node also publishes uncalibrated: rejected because no node reads the
  camera pixels, and uncalibrated every camera's sighting would be a separate, unfused pen event.
- A surface position in metres with its own flag (like `Gesture.position`): rejected, because the fusion
  doesn't need it and every consumer of pen events draws in projector pixels; it can be added once one
  needs it.
- Only `HOVER` and `DRAW`: the CNN has two outputs, so TipTrack's other states (`hover_far`,
  `undefined`) never come from a prediction.

## 2026-11-18: unused VIGITIA services removed, `sensor_msgs` dropped

### What changed
- Removed `GetExtrinsicCalibration`, `GetHomography`, `GetIntrinsicCalibration`, `GetProjectionAreaFrame`,
  `GetProjectionCorners` and `GetTransformedCoordinates` from `srv/` and `rosidl_generate_interfaces()`. No package
  of the framework used them.
- `GetProjectionAreaFrame` was the only interface referencing `sensor_msgs`, so `sensor_msgs` is gone from
  `find_package`, `DEPENDENCIES` and `package.xml`.
- `CMakeLists.txt` skips the copyright linter and cpplint: the license is declared once in `package.xml` without
  per-file headers, and the package has no C++ code.

### Why / alternatives
- The removed services are VIGITIA's pull-style calibration round trips. `projection_mapping`, `projection_corners`,
  `camera_info` and TF replace them, and `par_geometry` converts points locally. `GetProjectionAreaFrame` also sent
  images through a service, which the framework avoids.
- Rejected: keeping them for VIGITIA nodes that are not ported yet. A node being ported has to move to the
  framework's topics anyway, and git history keeps the definitions.
- Rejected: copyright headers in every file so the linter can run. One license declaration in `package.xml` is
  enough for a package of message definitions.

## 2026-11-14: `UpdateModel.model_name` renamed to `model_file_name`

### What changed
The request field of `srv/UpdateModel.srv` is `model_file_name` (a weights file in the detector's `models_dir`, empty
for the detector's `model_file_name` parameter). Callers: `object_detector` (server) and `transfer_learning_service`
in `ros2-par-framework-object-teaching` (client), both updated.

### Why / alternatives
- The field carries a file name, not a model's display name; the detector's parameter has the same name, so the
  request and the setting read alike. Logged although it is a rename, because it changes the interface every client
  builds against.
- Rejected: keeping `model_name` and only documenting it. It avoids an interface change, but leaves the one name in
  the chain that does not say it is a file.

## 2026-11-06: `FIST` gesture in `Gesture.msg`

### What changed
New constant `FIST="fist"`; `pixel`/`position` of a fist are the mean of the fingers' middle joints, `distance` and
`distance_palm_lengths` are -1.

### Why / alternatives
- `gesture_detector` publishes the fist as its own gesture; with depth, its height above the surface is the basis for
  detecting knocks later.
- Rejected: a separate message for hand postures. The fist is one more `gesture_type` with the same fields, so a new
  message would duplicate `Gesture`.

## 2026-10-22: package renamed to `par_framework_interfaces`

### What changed
`<name>` in `package.xml` and `project()` in `CMakeLists.txt` are `par_framework_interfaces` (formerly
`custom_interfaces`). Every consumer was renamed in the same pass (see `claude_usage_documentation.md` in
`ros2-par-framework`).

### Why / alternatives
- The old name described how the package came to exist rather than what it contains. Logged although it is a rename,
  because every consumer's imports and dependencies change.
- Rejected: a compatibility package under the old name. Nothing outside the framework's repositories needs it.

## 2026-10-12: `ProjectionMapping.msg` gets `projector_center`

### What changed
`ProjectionMapping.msg` gets `bool projector_center_valid` and `geometry_msgs/Point projector_center`, the projector's
optical centre in the table frame, in metres.

### Why / alternatives
- The projection mask has to find the projector pixel that lights a point above the table, e.g. a hand. The
  homography only covers the table plane; with the centre, the point is projected along its projector ray onto the
  table and then through the homography. The centre travels with the mapping, because it belongs to the same
  projector setup and goes stale with it.
- Rejected: all-zero coordinates as "not calibrated". The message family already uses explicit validity flags
  (`Gesture.msg`), and a consumer that skips the check would use the table origin as the centre.
- Rejected: a second homography for a raised plane. It fixes one more height, while the centre covers every height
  with three numbers.
- Rejected: a separate message and topic. The centre is only meaningful together with this homography, and two
  latched topics could disagree after a recalibration.

## 2026-10-12: `Gesture.msg` gets `pixel` and `position_valid`

### What changed
`Gesture.msg` gets `geometry_msgs/Point pixel` (the gesture point in camera pixels, always set) and
`bool position_valid` before `position`.

### Why / alternatives
- `gesture_detector` should also work without calibration, e.g. with a bare webcam. Without intrinsics and camera
  pose there is no table position, so the gesture needs a location that never depends on calibration.
- Rejected: reusing `position` with the camera frame as `frame_id` and pixels in x/y. The unit of `position` would
  silently depend on `frame_id`, and a consumer that does not check it reads pixels as metres.
- Rejected: NaN in `position` instead of a flag. NaN propagates silently through arithmetic, and `ray_valid` already
  sets the flag pattern in this message.

## 2026-10-10: `Gesture.msg` reworked, new `GestureList.msg`

### What changed
`Gesture.msg` replaces the VIGITIA fields (`string hand_observation_id`, `type`, bare `x`, `y`, `z`) with
`uint64 hand_id`, `handedness`, `gesture_type` (constants `PINCH`, `PINCH_OPEN`, `POINT`), a `geometry_msgs/Point
position` in the table frame, the thumb-index `distance` in metres and in palm lengths, and a pointing ray
(`ray_valid`, `ray_origin`, `ray_direction`, `ray_hit`). New `GestureList` (header + `Gesture[] gestures`), added to
`rosidl_generate_interfaces()`.

### Why / alternatives
- The `gesture_detector` node publishes the current gesture of every hand per frame. The old fields had no frame, a
  string id that did not match `HandLandmarks.id`, and no room for a distance or a ray. Positions are in the table
  frame (`world`, metres), the framework's common coordinates. `type` became `gesture_type` because `type` shadows a
  Python builtin. The palm-length distance exists because without a depth camera there is no metric one.
- Rejected: keeping `Gesture.msg` and adding new message names. Nothing consumes `Gesture`, so a second, similar
  message would only add confusion.
- Rejected: one event message per gesture start/end (as the VIGITIA node published). A per-frame list like
  `HandLandmarksList` keeps the detector stateless towards consumers, which derive clicks or holds themselves.
- Rejected: projector pixels in the message. That would tie the detector to the projector calibration.

## 2026-10-01: `PageList.msg`

### What changed
New `PageList` (header + `Page[] pages`) for `page_locator`, added to `rosidl_generate_interfaces()`.

### Why / alternatives
- The old VIGITIA node published one `Page` per message and only when a page moved, so a removed page was never
  announced. `page_locator` publishes all current pages as one list for every fiducials message, like
  `FiducialsList`; an absent page means it is gone.
- Rejected: keeping single `Page` messages and adding a "removed" flag. Consumers would have to track state, and the
  list is the convention every other detector here follows.

## 2026-09-29: `Object.center_3d` and `Object.hull_contour_3d`

### What changed
`msg/Object.msg` gets `geometry_msgs/Point center_3d` and `geometry_msgs/Point[] hull_contour_3d`: the object's
centre and hull outline on their rays at the depth of its top surface, in the optical frame, in metres. `center_3d`
is all 0 and `hull_contour_3d` empty without depth. The type hash changes, so every package using `Object` must be
rebuilt.

### Why / alternatives
- `object_detector` with `use_depth` fills them, as `fiducials_detector` fills `Fiducial.corners_3d`, and
  `rviz_bridge` draws the objects in 3D. Height above the table is not a field: consumers get it from `center_3d` via
  TF.
- Rejected: one depth value per contour point. Contour pixels lie on the edge, where the depth mixes the object with
  the table behind it.
- Rejected for now: an oriented 3D bounding box. No use case needs the orientation yet.

## 2026-09-25: `Fiducial.corners_3d`

### What changed
`msg/Fiducial.msg` gets `geometry_msgs/Point[] corners_3d`: the four vertices in the optical frame, in metres, in the
order of x0/y0 ... x3/y3, from a plane fitted to the depth inside the marker. Empty without depth.

### Why
`fiducials_detector` with `use_depth` fills it, and `rviz_bridge` draws the markers in 3D. The new field changes the
type hash, so every package using `Fiducial` must be rebuilt.

## 2026-09-24: `ProjectionMapping.msg` and `SetProjectionMapping.srv`

### What changed
- `msg/ProjectionMapping.msg`: header (`frame_id` = the table frame `world`, stamp = calibration time),
  `projector_width`/`projector_height`, `float64[9] homography` (row-major, `[u v w] = H [x y 1]`, x/y in metres on
  the table plane, pixel = `(u/w, v/w)`) and `reprojection_error` (RMS in projector pixels).
- `srv/SetProjectionMapping.srv`: `ProjectionMapping mapping` → `success`, `message`.

### Why / alternatives
- The table-to-projector homography is fitted by `projection_calibrator` and published latched on
  `/projection_mapping`. It replaces VIGITIA's `GetHomography`/`GetTransformedCoordinates` round trips.
- Rejected: a camera → projector homography. The table in metres is the framework's common frame; it carries the
  lens undistortion, and RViz and projection share it.
- Rejected: `float32[]` of any length (as in `GetHomography`). The fixed `float64[9]` states the shape and keeps
  precision.

## 2026-09-24: `HandLandmarksList.msg`

### What changed
New `msg/HandLandmarksList.msg` (header + `HandLandmarks[] hands`), listed in `rosidl_generate_interfaces()`.

### Why / alternatives
- The hand_landmarks node published one `HandLandmarks` per hand and nothing when no hand was visible, so consumers
  could not tell "no hands" from "no frames" or when all hands of a frame had arrived. The list follows `ObjectList`
  and `FiducialsList`.
- Rejected: flattened landmark arrays directly in one message per frame. It would change `HandLandmarks` itself and
  break the element type the ported VIGITIA consumers already know.

## 2026-09-24: `ProjectionCorners.msg` and `SetProjectionCorners.srv`

### What changed
- `msg/ProjectionCorners.msg`: a header (stamp = when the corners were selected, frame_id = the camera's optical
  frame), `image_width`/`image_height`, and `top_left`, `top_right`, `bottom_right`, `bottom_left` as
  `geometry_msgs/Point` in pixels of the raw camera image (z unused).
- `srv/SetProjectionCorners.srv`: a `ProjectionCorners` request, answered with `success` and a `message` that gives
  the reason on failure.

### Why / alternatives
- The corners of the projected image used to live only in a private INI file in the install space. A node now holds
  them, publishes them latched on `/projection_corners`, and stores new ones received through
  `set_projection_corners`, mirroring the camera's `camera_info` / `set_camera_info`.
- Rejected: `geometry_msgs/PolygonStamped`. Standard, but RViz offers it as a polygon and would draw the pixel values
  as metres.
- Rejected: reusing the VIGITIA `GetProjectionCorners.srv`, a request/response pull by camera name with integer
  coordinates.
- Rejected: a `geometry_msgs/Point[4]` array. The named fields make the order unambiguous.
