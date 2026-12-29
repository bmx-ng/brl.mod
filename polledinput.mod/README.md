# BRL.PolledInput

Standalone applications can continue to use `KeyDown`, `KeyHit`, `MouseX`, `MouseY`, `MouseDown`, `MouseHit` and `GetChar` after starting graphics. An application that hosts several games or previews can instead supply a separate input context for each one.

## Hosting game code

Create one `TPolledInputContext` per destination. Feed events as they arrive, then activate the context while calling the game. A game that only uses the polling functions needs no knowledge of its host.

```blitzmax
SuperStrict
Framework BRL.StandardIO
Import BRL.PolledInput
Import BRL.KeyCodes

Function UpdateGame()
    If KeyHit(KEY_SPACE) Then Print "Jump"
    Print MouseX() + ", " + MouseY()
End Function

Local input:TPolledInputContext = New TPolledInputContext
input.SetPointer(320, 240)
input.SetKey(KEY_SPACE, True)

Local previous:TPolledInputContext = SetPolledInputContext(input)
Try
    UpdateGame()
Finally
    SetPolledInputContext(previous)
End Try
```

The active context belongs to the calling thread. Restore the previous value even when callbacks can throw. Passing `Null` resumes normal system polling. A context does not install an event hook, change focus or capture the mouse.

- Feed key transitions with `SetKey` and committed characters with `AddChar`. Pass `True` as the third argument of `SetKey` for repeats.
- Use `SetPointer` for absolute coordinates or `AddMotion` for relative movement. Use `FlushMotion` when changing modes. `SetButton` records presses and releases. `AddWheel` accumulates wheel steps.
- Hit counters and speed readings are consumed independently. On focus loss call `input.FlushKeys()` and `input.FlushMouse(True)` to discard held inputs and unread movement.
- The host owns event processing. Scoped reads do not pump events. Blocking calls to `WaitKey`, `WaitChar` or `WaitMouse` raise an exception. Application termination and suspension remain application-wide.
