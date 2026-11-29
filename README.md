# Orbit Hop

A portrait Flutter game about timing radial hops between small planets.

## Run

```sh
flutter pub get
flutter run
```

Open the project folder in Android Studio or VS Code and choose an Android or iOS device.

## Controls and physics

- Tap the game area to jump straight out from the current planet at 600 px/s.
- There is no gravity. The dotted guide shows the current launch direction.
- A landing is registered within `planet radius + 12 px`; each new planet increases the score.
- Planets alternate rotation direction. Rotation speed starts at 1.1 rad/s and increases by 0.09 per point, up to 5 rad/s.
- The camera follows each successful landing. Missing a planet ends the run.
- Personal best is stored on-device.

The UI uses the project astronaut and the ten planet sprites. The astronaut switches between idle, orbit, takeoff, landing, and miss poses.
