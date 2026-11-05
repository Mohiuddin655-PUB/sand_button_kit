# sand_button_kit

The sand button: a coral fill with a fine grain of sand over it, lit from above so it looks a little raised. Under the finger the sand sinks
in, with a little kicked up around it, and settles back when the finger lifts; a drag leaves a furrow that fades. Every button in the app
with the sand on it is this kit. It has no ANOM dependency.

```dart
SandButton(onTap: go, height: 56, child: Text('Continue'));             // the coral, a stadium
SandButton(onTap: buy, gradient: plus, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), child: Text('Buy'));
SandButton(onTap: null, disabledColor: peach, child: Text('Continue')); // disabled: plain, no grain, no dent
SandButton(onTap: find, effect: (context, down, child) => Water(down: down, child: child), child: Text('Find')); // another press in place of the dent
SandFill(child: Text(r'$4.99'));                                        // the look without its own tap, inside a bigger button
```

The tap haptic comes from a `SandButtonScope` above the buttons, so it follows the app's own setting:

```dart
SandButtonScope(onTap: tapHaptic, child: app);
```

Colours are drawn as given; an app that remaps colours in dark passes them remapped. With the platform's reduced motion the dent is there
while pressed, with nothing moving and no furrow.
