# Written by Claude Code
# One tracked pen tip, fused from every camera that saw it. tiptrack publishes all pen tips of a frame
# set together as PenEventList. It needs each camera's projection mapping and publishes nothing without.
# stamp: the stamp of the camera frames the pen tip was found in. frame_id: empty, projector pixels
# have no TF frame.

std_msgs/Header header

# Tracking id: stays the same while the pen tip is followed from frame to frame
uint64 pen_id

# The pen tip is above the surface
uint8 HOVER=0
# The pen tip touches the surface
uint8 DRAW=1
uint8 state

# In projector pixels; may lie outside the projector image when the pen tip is beyond its edge.
# z unused.
geometry_msgs/Point projector_pixel
