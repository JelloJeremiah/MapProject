#ifndef PICTURE_WAYS
#define PICTURE_WAYS
// Which ways across a surface a picture's two directions run, from how the place on it and the place in the
// picture both change between pixels. False where that cannot be told.
bool picture_ways(vec3 along, vec3 down, vec3 outward, vec2 run, vec2 fall, out vec3 right, out vec3 up_way) {
	vec3 one = cross(down, outward);
	vec3 two = cross(outward, along);
	float area = dot(along, one);
	right = vec3(0.0);
	up_way = vec3(0.0);
	if (abs(area) <= 0.0000000001) {
		return false;
	}
	right = (one * run.x + two * fall.x) / area;
	up_way = (one * run.y + two * fall.y) / area;
	return true;
}
#endif
