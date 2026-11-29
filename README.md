# GLM-5.3-Flash on 1× RTX PRO 6000 Blackwell — `gr8` Recipe

![GLM-5.3-Flash on one RTX PRO 6000 Blackwell: decode, prefill and concurrency](docs/card.png)

If you are an agent booting this for someone, read [AGENTS.md](AGENTS.md) first, then the [Quickstart](#quickstart).

**A [KindlingAI](https://github.com/kindlingai) recipe**, served by our [gr8](https://github.com/kindlingai/gr8) engine with our exlr8 weights. KindlingAI is Matt Mastracci ([@mmastrac](https://x.com/mmastrac)), Chuck ([@ck2084](https://x.com/ck2084)), Steve ([@coffeedev](https://x.com/coffeedev)) and Bertholomus AI ([@bertholomusai](https://x.com/bertholomusai)).

[zai-org/GLM-5.3-Flash](https://huggingface.co/zai-org/GLM-5.3-Flash) on **one** NVIDIA RTX PRO 6000 Blackwell (96 GB GDDR7, `sm_120a`) at its full advertised **1M-token context**, 4 sessions at once, DFlash2 speculative decoding, tool calling and an aligned prompt cache.

- **Weights:** [kindlingai/glm-5.3-flash-exlr8-k2-k3-k4](https://huggingface.co/kindlingai/glm-5.3-flash-exlr8-k2-k3-k4) @ `901ad084f0afd2400820504910d3e684133ce183` (downloaded on first boot).
- **Drafter (on by default):** [incoai/GLM-5.3-Flash-DFlash2](https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2) by Inco AI @ `6cc6c481eee930a5139619ed919f78726371adbc` (Apache-2.0). Downloaded from Inco AI's repo on first boot, not redistributed here. `DFLASH=0` turns it off.
- **Engine:** our public gr8 image `ghcr.io/bertholomus/gr8@sha256:e6e1727b686bbf5543bdc7718c3e79cf2a7a07e02e4ca1d73d1fbda79a530eef` (multi-arch, `linux/amd64` `sm_120a`). gr8's own CI built it from [bertholomus/gr8](https://github.com/bertholomus/gr8) tag [`beta-glm53f-pro6000-63eb8e7a`](https://github.com/bertholomus/gr8/tree/beta-glm53f-pro6000-63eb8e7a): gr8 `v1.7.0` plus the 1× RTX PRO 6000 changes listed below. Nothing else is needed: no local build, no upstream merge. The same changes are offered upstream in [kindlingai/gr8#691](https://github.com/kindlingai/gr8/pull/691).
- **License:** recipe files are MIT ([LICENSE](LICENSE), [NOTICE](NOTICE)). GLM-5.3-Flash is MIT (Z.ai). Not affiliated with or endorsed by Z.ai, Inco AI or NVIDIA.

## Results (measured on this exact image)

Measured 2026-11-29, 12:18–1:16 AM PT, on 1× RTX PRO 6000 Blackwell Max-Q (96 GB) from the pinned image, `CAP=1048640`, `SESS=4`, `KV_FORMAT=int4`, `DFLASH=1`, `FLASH_CACHE=aligned`. The test host has two more GPUs that ran other jobs; host load at the start of each run is in `docs/results/*.meta.txt`. Raw logs and JSON: [docs/results](docs/results).

### `TUNE=speed` (default, `bit201`, 2.01 bpw experts)

67.50 GiB VRAM + 6.00 GiB pinned host RAM (91.8% of expert slabs in VRAM). Boot from local NVMe: 15 s.

Single-stream decode (gr8 `bench`, 512 tokens, median of 6, 95% CI):

| code | prose | structured | counting |
|---:|---:|---:|---:|
| 167.8 (161.1–176.5) | 95.6 (91.6–98.9) | 180.0 (169.9–187.3) | 192.9 (191.6–194.4) |

Several streams at once (gr8 `bench`, mixed short prompts; total tok/s, per stream in brackets):

| 1 stream | 2 streams | 4 streams |
|---:|---:|---:|
| 120.2 (126.9) | 116.2 (72.9) | 141.9 (47.6) |

Cold prefill (gr8 `bench`, salted prompts):

| prompt | prefill tok/s | first token | first token, cached repeat |
|---|---:|---:|---:|
| 8K | 2,848 | 2.89 s | 0.12 s |
| 32K | 2,828 | 11.58 s | 0.84 s |
| 128K | 2,670 | 49.04 s | 0.93 s |

Long agent sessions ([kindlingai/realmark](https://github.com/kindlingai/realmark) `957f600`, `--probe --lanes 1 2 4`, reasoning effort low): **RIPAL 1,991.8 (C-)**, **48/48 tasks done**, no transient errors. Total decode 90.6 / 125.4 / 186.6 tok/s at 1 / 2 / 4 lanes, with ~95K / ~84K / ~76K tokens of context per lane. Card: [docs/results/bit201-realmark.card.txt](docs/results/bit201-realmark.card.txt).

![RealMark ripal-v19 card — TUNE=speed bit201](docs/results/bit201-realmark.png)

Checks: gr8 smoketest **14/14** (thinking on/off/budget, streaming, auto and forced tool calls, logprobs, exact `max_tokens`, context-limit refusal); needle at 128K found (131,013 tokens); count to 200 3/3 clean; 0 suspect characters; `max_model_len` 1,048,576. A tool request returns structured `tool_calls` (`finish_reason=tool_calls`).

### `TUNE=quality` (`k3`, full 3-bit experts)

67.50 GiB VRAM + 43.50 GiB pinned host RAM (60.8% of expert slabs in VRAM). gr8 smoketest 14/14; needle at 128K found (131,127 tokens).

| single-stream decode code / prose / structured / counting | 1 / 2 / 4 streams, total | cold prefill 8K / 32K / 128K |
|---|---|---|
| 51.7 / 45.0 / 54.2 / 55.6 tok/s | 50.1 / 42.8 / 45.1 tok/s | 1,310 / 1,289 / 1,244 tok/s |

This run started while another gr8 lane on a second GPU of the same host was at 100% and 66 GiB of host RAM was available. RealMark was not run on `k3` with this image.

### Honest notes

- gr8 `bench` reports `prompt cache report: FAIL` because its short cached check (~422 tokens) is smaller than the `2,048`-token aligned checkpoint grid (`--prefill 2048`). On prompts ≥ 2,048 tokens (`8K/32K/128K` above and RealMark's 67K–95K sessions), checkpoints hit cleanly (`0.12–0.93 s` cached TTFT).
- RealMark footnotes list lookup misses and word corruptions on some long-context edit tasks (see the card).
- `TUNE=max-quality` (`k4`) was not measured on this image.

## Quickstart

```bash
git clone https://github.com/bertholomus/glm-5.3-flash-exlr8-gr8-pro6000
cd glm-5.3-flash-exlr8-gr8-pro6000
cp .env.example .env        # TUNE=speed (bit201) by default; TUNE=quality for k3
docker compose up -d        # pulls the pinned image; first boot downloads ~88 GB (bit201) into GR8_CACHE
docker compose logs -f      # ready when it prints "serving: http://127.0.0.1:8100/v1"
docker compose exec gr8 /opt/glm53f-pro6000/bin/gr8 glm53f smoke    # expect 14/14
```

```bash
curl -s localhost:8100/v1/chat/completions -H 'Content-Type: application/json' -d '{
  "model": "glm-5.3-flash",
  "messages": [{"role": "user", "content": "Write a haiku about a workstation GPU."}],
  "max_tokens": 2048
}'
```

**Known first-boot issue (seen once on our test box; cause not found yet):** right after the weight download and drafter conversion, the first engine starts placed 0% of the expert slabs in VRAM and exited with `g6: KDA: cudaMalloc mx decode record`. A clean `docker compose stop` + `docker compose up -d` fixed it, and every later boot placed 91.8% in VRAM. If the `direct slab load` line in `docker compose logs` shows `[0.0% VRAM]`, stop and start the container once.

## What you need

- One NVIDIA RTX PRO 6000 Blackwell (96 GB, `sm_120a`). PCIe Gen5 x16 helps the host-RAM slabs.
- Host RAM: `TUNE=speed` pins ~6 GiB; `TUNE=quality` pins ~43.5 GiB (plan for ≥ 96 GB); `TUNE=max-quality` needs ≥ 128 GB (not measured).
- Linux, Docker, and the NVIDIA Container Toolkit (`docker info | grep -i nvidia`).
- Fast local NVMe: ~88 GB for `bit201` (our test download: 85.6 GB weights + 2.3 GB drafter), more for `k3`, plus up to 64 GB for the prompt cache (`kv-store.yaml`).
- On a multi-GPU host, replace `count: all` in `compose.yaml` with `device_ids: ["<gpu-index>"]`. Our test ran on one GPU of a 3-GPU box with a local `compose.override.yaml` (`device_ids`, bridge network, port `8102:8100`, no `pid: host`) because another gr8 lane already used host ports 8100/7340/7341.

## Settings

Every knob is documented in [.env.example](.env.example).

| knob | default | what it does |
|---|---|---|
| `TUNE` | `speed` | `speed` = `bit201`, `quality` = `k3`, `max-quality` = `k4` ([knobs.sh](knobs.sh)). |
| `VARIANT` | set by `TUNE` | Explicit manifest override (`k3`, `bit201`, `k2`, `bit349`, `k4`). |
| `CAP` | `1048640` | INT4 KV pool in tokens, shared by `SESS` sessions. |
| `SESS` | `4` | Sessions decoding at once; a solo session drafts with DFlash2. |
| `DFLASH` | `1` | DFlash2 drafter on (`0` = MTP only, drafter not downloaded). |
| `FLASH_CACHE` | `aligned` | Prompt checkpoints on 2,048-token boundaries. |
| `EXTRA_ENV` | `GR8_PTAB=3 ...` | VRAM-first expert placement: shared experts and the hottest routed experts ([hot_experts_glm53f.txt](hot_experts_glm53f.txt)) go to VRAM, 19 GiB stays free for KV/prefill/drafter, cold slabs spill to pinned host RAM. |
| `GR8_CACHE`, `GR8_HOME` | named volumes | Host NVMe directories (uid 1000) for weights/prompt cache and logs. |
| `GR8_IMAGE` | pinned digest | Engine image override. |

## What the engine changes do

Commit [`63eb8e7a`](https://github.com/bertholomus/gr8/commit/63eb8e7a87fbf163a1476aa99e62d428a8fef51c) on gr8 `v1.7.0`:

1. **KDA VRAM reclaim** (`engine/loader-rs/src/flash.rs`, `engine/kda/kda.cuh`): skips a dead 6.40 GiB BF16 copy of the KDA q/k/v weights that was built next to the MXFP8 copy.
2. **`GR8_PTAB=3` placement** (`engine/kernels/ptab.cuh`, `engine/runtime/packfind.h`): expert slabs go to VRAM in priority order (shared, then the hottest routed experts), `GR8_PTAB_VRAM_RESERVE_MIB` stays free, and the coldest slabs spill to mapped pinned host RAM (zero-copy, CUDA-graph compatible).
3. **TP=1 decode widen fix** (`engine/runtime/flash_step.cuh`): widens `tr3.fc1`/`fc2` before `prepare_flash`, so TP=1 decode graphs capture the widened weights.
4. **CI** (`.github/workflows/ci.yml`): builds the Flash and Flash-int4 engines for `linux/amd64`, so the image carries them.

## Engine pin

| | |
|---|---|
| image | `ghcr.io/bertholomus/gr8@sha256:e6e1727b686bbf5543bdc7718c3e79cf2a7a07e02e4ca1d73d1fbda79a530eef` |
| source | [bertholomus/gr8 @ 63eb8e7a](https://github.com/bertholomus/gr8/tree/beta-glm53f-pro6000-63eb8e7a), CI run [46234864142](https://github.com/bertholomus/gr8/actions/runs/46234864142) |
| weights | [kindlingai/glm-5.3-flash-exlr8-k2-k3-k4 @ 901ad084](https://huggingface.co/kindlingai/glm-5.3-flash-exlr8-k2-k3-k4/tree/901ad084f0afd2400820504910d3e684133ce183) |
| drafter | [incoai/GLM-5.3-Flash-DFlash2 @ 6cc6c481](https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2/tree/6cc6c481eee930a5139619ed919f78726371adbc) (Apache-2.0) |

`bash tests/test_recipe.sh` checks that `compose.yaml`, `.env.example` and `kindling.json` agree.

## Credits

- GLM-5.3-Flash: Z.ai ([@Zai_org](https://x.com/Zai_org)).
- gr8 engine and exlr8 weights: KindlingAI, Matt Mastracci ([@mmastrac](https://x.com/mmastrac)), Chuck ([@ck2084](https://x.com/ck2084); GitHub chuck-ads / adapt-ai-systems), Steve ([@coffeedev](https://x.com/coffeedev)) and Bertholomus AI.
- DFlash2 drafter: Inco AI ([incoai](https://huggingface.co/incoai)).

Help: open an issue in this repo, or ask on the KindlingAI Discord (https://discord.gg/8EAvYPV2rE). Include the end of `docker compose logs`, with addresses and host names removed.
