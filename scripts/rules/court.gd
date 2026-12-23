extends RefCounted
## Court measurements in metres. The net is at z = 0, the player's side is +z.

const HALF_LENGTH := 11.885
const SINGLES_HALF := 4.115
const DOUBLES_HALF := 5.485
const SERVICE_LINE := 6.40
const POST_X := 6.40
const NET_CENTER := 0.914
const NET_POST := 1.07
const BALL_RADIUS := 0.0335


static func net_height(x: float) -> float:
	return lerpf(NET_CENTER, NET_POST, clampf(absf(x) / POST_X, 0.0, 1.0))


## True if a bounce at `p` is in, on the side given by `side` (+1 near, -1 far).
## A ball that touches a line is in.
static func is_in(p: Vector3, side: float) -> bool:
	var depth := p.z * side
	return depth > 0.0 and depth <= HALF_LENGTH + BALL_RADIUS \
		and absf(p.x) <= SINGLES_HALF + BALL_RADIUS


## True if a serve bouncing at `p` is in the box on side `side`, on the half given
## by `half` (-1 is x < 0, +1 is x > 0).
static func in_service_box(p: Vector3, side: float, half: float) -> bool:
	var depth := p.z * side
	return depth > 0.0 and depth <= SERVICE_LINE + BALL_RADIUS \
		and p.x * half >= -BALL_RADIUS and absf(p.x) <= SINGLES_HALF + BALL_RADIUS
