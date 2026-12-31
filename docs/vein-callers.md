# Who calls `audio.split`?

Suppose you're reviewing a change to the signature of `audio.split` in [Vein](https://github.com/AidenGeunGeun/Vein), an open-source transcription app written in Blood. Centrifuge's JSON report gives you the named callers and where each starts, so you can jump straight to the functions that need review.

![Terminal demo showing four named callers, the call inside Audible.finish_side, and a successful compiler check after adding the argument](vein-callers.gif)

## Find the callers

Put the [Centrifuge v0.1.7 binary](https://github.com/amirs18/centrifuge/releases/tag/v0.1.7) and [jq](https://jqlang.org/) on your PATH. Run the following in a fresh directory. The lookup reads the checked-out source and works without the Blood compiler.

```sh
git clone --depth 1 https://github.com/amirs18/centrifuge.git
git init -q Vein
git -C Vein fetch --depth 1 https://github.com/AidenGeunGeun/Vein.git \
  ef0fa3ee3c36af08c2baff8187bcc415663c3f75
git -C Vein checkout --detach FETCH_HEAD
cd Vein

centrifuge reuse . --format json |
  jq -r --arg module audio --arg name split -f ../centrifuge/docs/direct-callers.jq
```

```text
Audible.finish_side    app/sides.blood:32
answer                 engine/main.blood:180
run                    engine/measure/main.blood:93
Clip.of                engine/tuning.blood:21
```

The line numbers point to the function declarations. For example, the call inside `Audible.finish_side` is on [the next line](https://github.com/AidenGeunGeun/Vein/blob/ef0fa3ee3c36af08c2baff8187bcc415663c3f75/app/sides.blood#L32-L33).

```sh
grep -nFo 'audio.split(a.samples[begin..])' app/sides.blood
```

## Verify the signature change

The [demo patch](vein-split.patch) makes the existing length limit an explicit argument. Each caller still passes the original `LONGEST` constant, including the calls in tests. Centrifuge's graph covers named functions and excludes test blocks. On a machine with [Blood 0.0.26](https://github.com/anomalyco/blood/releases/tag/v0.0.26), `blood show --callers audio.split` can also list callers in test blocks.

From the Vein checkout, apply the patch and verify it. These commands were run on Apple Silicon.

```sh
git apply ../centrifuge/docs/vein-split.patch
blood check
blood test engine/audio/audio_tests.blood -k 'a part starts at the quietest tenth'
blood test engine/audio/audio_tests.blood -k 'the last part is not a short one'
```

The compiler check passes, and both focused tests pass. The [benchmark](../benchmarks/agents/README.md#example-agent-lookup) uses the same caller lookup as an agent task.
