# Standalone live ETA snapshot published on /mission/eta.

uint8 mission_state
string route_name
float32 distance_remaining_m
float32 estimated_time_remaining_sec
# Unix wall-clock arrival time. Only meaningful when eta_valid is true.
builtin_interfaces/Time estimated_completion_time
bool eta_valid
