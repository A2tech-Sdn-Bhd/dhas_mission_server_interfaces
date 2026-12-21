# `mission_server_interfaces`

## Table of Contents

- [Overview](#overview)
- [Installation & Build](#installation--build)
- [Nodes / Executables](#nodes--executables)
- [Launch Files](#launch-files)
- [Interfaces](#interfaces)
- [Configuration](#configuration)
- [Testing](#testing)
- [Known Issues](#known-issues)
- [Glossary](#glossary)

## Overview

`mission_server_interfaces` is the ROS 2 interface-contract package for mission and route lifecycle control built on top of `hybrid_smooth_path_follower`. It defines the messages used to report mission state and progress, services used to enumerate and load routes and request a return home, and the actions used to run a named route and to return to the dock after an aborted mission. It contains no runtime node implementation. The consumers are `mission_server` and `route_follower_node` (package `hybrid_smooth_path_follower`); some interface comments still use that node's old name, `visual_debug_node`. The package version is `0.1.0` and its build type is `ament_cmake` (`package.xml:4-8`, `package.xml:19-21`). The intended ROS distribution is not declared in the package files **[UNCLEAR — verify]**.

### Dependencies

All declared dependencies are standard external ROS 2 packages rather than packages implemented in this package or identified as part of the same workspace.

| Name | Dependency type | Declared/used at | Internal or external | Purpose |
|---|---|---|---|---|
| `ament_cmake` | `buildtool_depend` | `package.xml:10`; `CMakeLists.txt:8` | External | CMake build-system integration and package export |
| `rosidl_default_generators` | `buildtool_depend` | `package.xml`; `CMakeLists.txt` | External | Generates language bindings and type-support code from `.msg`, `.srv`, and `.action` files |
| `rosidl_default_runtime` | `exec_depend` | `package.xml` | External | Runtime support for generated ROS interfaces |
| `builtin_interfaces` | `depend` | `package.xml`; `CMakeLists.txt`; mission state/action definitions | External | Carries the absolute estimated completion time |
| `ament_lint_common` | `test_depend` | `package.xml:19` | External | Common ROS 2 lint-test dependency set |
| `ament_lint_auto` | CMake test dependency, reached through the lint dependency set | `CMakeLists.txt:24-27` | External | Discovers and registers lint tests when `BUILD_TESTING` is enabled |

There are no non-ROS system/SDK dependencies. The package is a member of the
`rosidl_interface_packages` group. Its interfaces use ROS IDL primitives,
`builtin_interfaces/Time`, and its own `mission_server_interfaces/RouteInfo`
type.

## Installation & Build

Install dependencies and build from the ROS 2 workspace root (the directory containing `src/`):

```bash
source /opt/ros/<distro>/setup.bash
rosdep install --from-paths src --ignore-src -r -y
colcon build --packages-select mission_server_interfaces
source install/setup.bash
```

No package-specific `colcon` flags are required or encoded in the repository. Replace `<distro>` with the intended ROS distribution; that distribution is **[UNCLEAR — verify]**.

`rosidl_generate_interfaces()` generates code for all eight definitions listed in `CMakeLists.txt:12-22`. The exact generated language bindings and middleware type-support libraries depend on the generator/type-support packages available in the selected ROS installation. `ament_package()` publishes the package metadata (`CMakeLists.txt:29`). There are no handwritten executables, libraries, custom CMake targets, or explicit `install()`/`ament_export_*()` calls; installation of the generated interfaces is handled by the ROSIDL and ament machinery.

For GNU C++ or Clang builds, the package adds `-Wall -Wextra -Wpedantic` globally (`CMakeLists.txt:4-6`). This primarily affects any generated or CMake-compiled targets because the package has no handwritten C++.

No runtime dependencies omitted from `package.xml` were found. The external implementations and their route data may have additional dependencies, but they are outside this package **[UNCLEAR — verify]**.

## Nodes / Executables

This package defines no nodes or executables. Consequently, it creates no publishers, subscriptions, service/action endpoints, parameters, callback groups, executors, lifecycle nodes, or composable components. Runtime endpoint names are chosen by packages that consume these generated interfaces.

The `/mission/state` topic is mentioned as a public, latched endpoint in `msg/MissionState.msg:1`, but no node in this package creates it or establishes its QoS. `mission_server` publishes it with transient-local, reliable, depth-1 QoS. Because there are fewer than two internal nodes, an internal node/topic Mermaid graph is not applicable.

## Launch Files

There is no `launch/` directory and no launch file is installed by `CMakeLists.txt`. The package declares no launch arguments, starts no processes or components, applies no launch conditions, and loads no parameter files.

## Interfaces

The package generates three messages, three services, and two actions. No bounded strings or bounded arrays are used.

There is no `MissionEta` message: it was removed in `6ff0944`. `mission_server` publishes `/mission/eta` as a plain `std_msgs/msg/Float32` (seconds remaining), and the full estimate travels in the ETA fields of `MissionState` and of the action feedback.

### Messages

#### `MissionState.msg`

Public mission-server state, documented as being latched on `/mission/state` (`msg/MissionState.msg:1`).

State constants (`msg/MissionState.msg:3-16`):

| Constant | Value | Meaning |
|---|---:|---|
| `STATE_IDLE` | `0` | Idle |
| `STATE_LOADED` | `1` | A route is loaded |
| `STATE_RUNNING` | `2` | Mission execution is active |
| `STATE_PAUSED` | `3` | Mission execution is paused |
| `STATE_RETURNING_HOME` | `4` | Return-home traversal is active |
| `STATE_COMPLETED` | `5` | Mission completed |
| `STATE_ABORTED` | `6` | Mission aborted |
| `STATE_BLOCKED` | `7` | Planner vetoed the path; the controller remains armed and braked pending recovery. On a persistent block `mission_server` first starts a reverse return home, and aborts only if that is blocked too |

| Field | Type | Description |
|---|---|---|
| `state` | `uint8` | Current state, expected to use one of the constants above; enforcement is left to consumers |
| `route_name` | `string` | Active/loaded route name; behavior when no route is active is **[UNCLEAR — verify]** |
| `status_message` | `string` | Human-readable status detail |
| `current_index` | `int32` | Current waypoint index; indexing origin and sentinel values are **[UNCLEAR — verify]** |
| `total_waypoints` | `int32` | Total number of waypoints |
| `distance_remaining_m` | `float32` | Remaining route distance in metres |
| `estimated_time_remaining_sec` | `float32` | Live estimated drive time remaining in seconds |
| `estimated_completion_time` | `builtin_interfaces/Time` | Estimated Unix wall-clock arrival time; zero when invalid |
| `eta_valid` | `bool` | Whether the completion timestamp is currently meaningful |

The completion timestamp is invalid while a mission is paused or blocked,
because the duration of the delay cannot be predicted. Consumers may still
show `estimated_time_remaining_sec` as the remaining drive time.

For `STATE_BLOCKED`, the comments say recovery occurs when external `plan_safe` returns, and that `mission.obstacle_wait_timeout_sec` controls eventual abort (`msg/MissionState.msg:11-15`). The comment is out of date: at the timeout `mission_server` starts a reverse return home, and only a second timeout aborts. Neither item is defined by this interface package.

#### `MissionProgress.msg`

Structured follower progress, published by `route_follower_node` on `/route_follower/mission_progress` and consumed by `mission_server` (`msg/MissionProgress.msg:1-2`; the comment calls the publisher `visual_debug_node`, its old name).

| Field | Type | Description |
|---|---|---|
| `current_index` | `int32` | Current waypoint index; indexing origin and sentinel values are **[UNCLEAR — verify]** |
| `total_waypoints` | `int32` | Total number of waypoints |
| `segment_progress_ratio` | `float32` | Progress through the current segment; range/clamping is **[UNCLEAR — verify]** |
| `distance_remaining_m` | `float32` | Remaining route distance in metres |
| `is_complete` | `bool` | Whether follower traversal is complete |

#### `RouteInfo.msg`

Metadata for one route in the external routes library (`msg/RouteInfo.msg:1`).

| Field | Type | Description |
|---|---|---|
| `name` | `string` | Route name |
| `description` | `string` | Human-readable route description |
| `yaml_path` | `string` | Path to the route YAML file |
| `waypoint_count` | `int32` | Number of waypoints in the route |
| `total_length_m` | `float32` | Total route length in metres |
| `is_loop` | `bool` | Whether the route loops |
| `estimated_duration_min` | `float32` | Drive-time estimate in minutes |

The duration is intended to come verbatim from the route YAML's `estimated_duration_min`; if absent, the external loader computes `total_length_m / routes.nominal_speed_mps / 60` (`msg/RouteInfo.msg:9-11`). The YAML schema and loader are not included here.

### Services

#### `LoadRoute.srv`

Internal request for `route_follower_node` (called `visual_debug_node` in the comment) to swap its waypoint list to a specified file (`srv/LoadRoute.srv:1-2`). It is served at `/route_follower/load_route`.

| Direction | Field | Type | Description |
|---|---|---|---|
| Request | `yaml_path` | `string` | Route YAML file to load |
| Request | `reset_progress` | `bool` | Whether the consumer should reset route progress |
| Response | `success` | `bool` | Whether the load operation succeeded |
| Response | `message` | `string` | Human-readable result detail |
| Response | `waypoint_count` | `int32` | Number of waypoints loaded; failure value is **[UNCLEAR — verify]** |

#### `ListRoutes.srv`

Enumerates routes discovered in an externally configured routes directory (`srv/ListRoutes.srv:1`). The service endpoint name and directory parameter are not defined here.

| Direction | Field | Type | Description |
|---|---|---|---|
| Request | _(empty)_ | — | No request data |
| Response | `routes` | `mission_server_interfaces/RouteInfo[]` | Discovered route metadata |

#### `ReturnHome.srv`

Requests travel to the home location, described as the first/last waypoint of the active route, using the shorter forward or reverse direction (`srv/ReturnHome.srv:1-2`). The endpoint name is not defined here.

| Direction | Field | Type | Description |
|---|---|---|---|
| Request | _(empty)_ | — | No request data |
| Response | `success` | `bool` | Whether the request succeeded |
| Response | `message` | `string` | Human-readable result detail |
| Response | `chosen_direction` | `string` | Selected travel direction; `mission_server` returns `forward` or `reverse` (empty on rejection) |
| Response | `distance_m` | `float32` | Return path distance in metres; failure value is **[UNCLEAR — verify]** |

### Actions

#### `RunMission.action`

Starts a mission for a named route and reports progress until a terminal result (`action/RunMission.action:1-13`). The action endpoint name is not defined here.

Goal:

| Field | Type | Description |
|---|---|---|
| `route_name` | `string` | Route to execute |

Result:

| Field | Type | Description |
|---|---|---|
| `success` | `bool` | Whether the mission succeeded |
| `message` | `string` | Human-readable terminal detail |
| `final_state` | `uint8` | Terminal state; `mission_server` uses `MissionState` constants |

Feedback:

| Field | Type | Description |
|---|---|---|
| `state` | `uint8` | Current mission state; `mission_server` uses `MissionState` constants |
| `current_index` | `int32` | Current waypoint index; indexing origin and sentinel values are **[UNCLEAR — verify]** |
| `total_waypoints` | `int32` | Total number of waypoints |
| `distance_remaining_m` | `float32` | Remaining route distance in metres |
| `estimated_time_remaining_sec` | `float32` | Live estimated drive time remaining in seconds |
| `estimated_completion_time` | `builtin_interfaces/Time` | Estimated Unix wall-clock arrival time; zero when invalid |
| `eta_valid` | `bool` | Whether the completion timestamp is currently meaningful |

#### `ReturnToDock.action`

Drives the robot home along a route after an aborted mission, joining the route at the nearest point, then docks (`action/ReturnToDock.action`). `mission_server` serves it at `/mission/return_to_dock`.

Goal:

| Field | Type | Description |
|---|---|---|
| `route_name` | `string` | Route to drive home along; empty uses the mission `mission_server` saved to disk |
| `ignore_obstacles` | `bool` | Plan as if no blocked spots were recorded (the operator has cleared them) |

Result:

| Field | Type | Description |
|---|---|---|
| `success` | `bool` | Whether the robot got home and docked |
| `message` | `string` | Human-readable terminal detail, including the rejection reason |
| `final_state` | `uint8` | Terminal `MissionState` value |
| `chosen_direction` | `string` | `forward`, `reverse` or `dock_only`; empty if planning did not finish |

Feedback: the same fields as `RunMission`.

## Configuration

There is no `config/` directory or YAML file in this package, and the build does not install configuration assets. Interface comments refer to configuration owned elsewhere:

| Referenced setting/data | Meaning | Defined/loaded here? |
|---|---|---|
| `mission.obstacle_wait_timeout_sec` | Planner-block duration before `mission_server` starts a reverse return home (600 s) | No; referenced by `msg/MissionState.msg:15` |
| `routes.nominal_speed_mps` | Nominal speed used in fallback duration calculation | No; referenced by `msg/RouteInfo.msg:11` |
| Route YAML `estimated_duration_min` | Optional explicit drive-time estimate | No; referenced by `msg/RouteInfo.msg:9-10` |
| Route YAML waypoint/schema data | Route definition loaded through `LoadRoute` | No; schema and files are outside this package |

The owning nodes, parameter declarations/defaults, route YAML schema, and launch-time loading paths are **[UNCLEAR — verify]** because their packages are not included here.

## Testing

When `BUILD_TESTING` is enabled, CMake loads `ament_lint_auto` and calls `ament_lint_auto_find_test_dependencies()` (`CMakeLists.txt:24-27`). The declared lint bundle is `ament_lint_common` (`package.xml:19`); individual lint checks are not enumerated in this repository and depend on the installed ROS distribution. In a local ROS 2 Humble run, the bundle registered `copyright`, `lint_cmake`, and `xmllint`.

Run the package tests from the workspace root:

```bash
colcon test --packages-select mission_server_interfaces
colcon test-result --verbose
```

Notable gaps:

- There is no `test/` directory.
- There are no unit, integration, launch, or runtime endpoint compatibility tests.
- There are no explicit tests of constants, field semantics, route-file behavior, QoS compatibility, or generated-binding use from C++/Python.
- Runtime behavior cannot be tested here because this package contains definitions only.

Validation performed while preparing this README:

- ROSIDL generation completed successfully with `colcon build` under ROS 2 Humble.
- `lint_cmake` passed.
- `copyright` failed because `LICENSE` and `CONTRIBUTING.md` are missing.
- `xmllint` could not load the remote `package_format3.xsd` while network access was restricted; this result does not establish that `package.xml` itself is malformed.

## Known Issues

- No `TODO`, `FIXME`, `HACK`, `XXX`, or deprecated-code marker occurs in the original build or interface files.
- `package.xml:8` declares `Apache-2.0`, but there is no `LICENSE` file. This also causes the current `ament_copyright` test to fail; that test additionally reports the absent `CONTRIBUTING.md`.
- `msg/MissionState.msg:1` calls `/mission/state` “latched,” but a message definition cannot enforce topic QoS. ROS 2 consumers must explicitly select compatible durability (normally transient-local for latch-like behavior), reliability, history, and depth. The actual publisher/subscriber QoS is absent, so compatibility is **[UNCLEAR — verify]**.
- `msg/MissionState.msg:11-15` refers to `plan_safe` and `mission.obstacle_wait_timeout_sec`, but their types, source, defaults, and implementation are outside this package.
- `msg/RouteInfo.msg:9-11` documents route-YAML fields and `routes.nominal_speed_mps`, but no schema, example, parameter declaration, loader, or numeric edge-case policy is included.
- `srv/ReturnHome.srv:1-2` defines “home” as the first/last active-route waypoint and chooses forward or reverse, but tie-breaking and the vocabulary of `chosen_direction` are unspecified here. `mission_server` returns `forward` or `reverse`.
- The unsigned action `state`/`final_state` fields do not formally reference `MissionState` constants. In practice `mission_server` fills them with `MissionState` values.
- `msg/MissionState.msg:14-15` says a persistent block aborts; `mission_server` actually starts a reverse return home first. `msg/MissionProgress.msg:1` and `srv/LoadRoute.srv:1` name `visual_debug_node`, the old name of `route_follower_node`.
- `CMakeLists.txt.bak` and `package.xml.bak` sit in the source tree; they are git-ignored and unused.
- The intended ROS 2 distribution is not declared. Generated API details and the exact lint set can therefore vary **[UNCLEAR — verify]**.
- Endpoint names, QoS profiles and behaviour are owned by the consuming packages: see the `mission_server` README and `INTEGRATION.md` (`/mission/run`, `/mission/return_to_dock`, `/mission/state`, `/mission/eta`, `/mission/*` services) and the `hybrid_smooth_path_follower` README (`/route_follower/load_route`, `/route_follower/mission_progress`).
- Generated ROSIDL source is a build artifact and is not committed. Generation was verified under Humble, but output and compatibility for the package's unspecified target distribution remain **[UNCLEAR — verify]**.

## Glossary

| Term | Meaning in this package |
|---|---|
| Mission | Execution of a named waypoint route through a sequence of mission states |
| Route | YAML-backed waypoint sequence with metadata such as length, loop status, and estimated duration |
| Route lifecycle | Loading, running, pausing/blocking, completing/aborting, and returning home for a route |
| Home | First or last waypoint of the active route, according to `ReturnHome.srv` |
| Follower | External path-following implementation; comments name `hybrid_smooth_path_follower` |
| `mission_server` | External node/system expected to manage route lifecycle and consume follower progress |
| `visual_debug_node` | Old name, still used in some comments, of `route_follower_node`: the progress producer and waypoint-list loader |
| `plan_safe` | External planner-safety indication whose recovery clears `STATE_BLOCKED`; exact interface is not defined here |
| Latched | ROS 1 terminology for retaining the latest sample for late subscribers; the analogous ROS 2 behavior requires compatible transient-local QoS |
| ROSIDL | ROS Interface Definition Language tooling that generates code and type support from message, service, and action definitions |
| QoS | Quality of Service policies governing ROS 2 endpoint delivery, including reliability, durability, history, and depth |
