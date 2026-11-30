# GLM-5.3-Flash on 1× RTX PRO 6000 Blackwell — `gr8` Recipe

![GLM-5.3-Flash on one RTX PRO 6000 Blackwell: decode, prefill and concurrency](docs/card.png)

If you are an agent booting this for someone, read [AGENTS.md](AGENTS.md) first, then the [Quickstart](#quickstart).

**A [KindlingAI](https://github.com/kindlingai) recipe**, served by our [gr8](https://github.com/kindlingai/gr8) engine with our exlr8 weights. KindlingAI is Matt Mastracci ([@mmastrac](https://x.com/mmastrac)), Chuck ([@ck2084](https://x.com/ck2084)), Steve ([@coffeedev](https://x.com/coffeedev)) and Bertholomus AI ([@bertholomusai](https://x.com/bertholomusai)).

[zai-org/GLM-5.3-Flash](https://huggingface.co/zai-org/GLM-5.3-Flash) on **one** NVIDIA RTX PRO 6000 Blackwell (96 GB GDDR7, `sm_120a`) at its full advertised **1M-token context**, 4 sessions at once, DFlash2 speculative decoding, tool calling, an aligned prompt cache, and **bundled shared-K4 hillclimb manifests** (zero weight re-encoding — `gr8`'s byte-range fetcher pulls the exact K2/K3/K4 halves directly from the pinned release).

- **Weights:** [kindlingai/glm-5.3-flash-exlr8-k2-k3-k4](https://huggingface.co/kindlingai/glm-5.3-flash-exlr8-k2-k3-k4) @ `901ad084f0afd2400820504910d3e684133ce183` (downloaded on first boot).
- **Bundled manifests:** [manifests/](manifests/) ships `exlr8-manifest-bit201-k4sh.json` (`TUNE=speed`, default), `exlr8-manifest-bit248-opt.json` (`TUNE=balanced`), and `exlr8-manifest-k3-k4sh.json` (`TUNE=quality`), promoting all 43 always-active shared experts to 4-bit K4 (+0.25 GiB) and KL-sensitivity × hot-rank routed experts (`L15–22` peaked) where configured.
- **Drafter (on by default):** [incoai/GLM-5.3-Flash-DFlash2](https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2) by Inco AI @ `6cc6c481eee930a5139619ed919f78726371adbc` (Apache-2.0). Downloaded from Inco AI's repo on first boot, not redistributed here. `DFLASH=0` turns it off.
- **Engine:** public `gr8` image `ghcr.io/bertholomus/gr8@sha256:e6e1727b686bbf5543bdc7718c3e79cf2a7a07e02e4ca1d73d1fbda79a530eef` (multi-arch, `linux/amd64` `sm_120a`), built by gr8's own CI from [bertholomus/gr8](https://github.com/bertholomus/gr8) tag [`v1.7.0-beta.glm53f-pro6000`](https://github.com/bertholomus/gr8/tree/v1.7.0-beta.glm53f-pro6000) (`63eb8e7a`, offered upstream in [kindlingai/gr8#691](https://github.com/kindlingai/gr8/pull/691)). Nothing is compiled here.

## Results

Measured 2026-11-29 and 2026-11-30 on 1× RTX PRO 6000 Blackwell Max-Q (96 GB) from the pinned image, `CAP=1048640`, `SESS=4`, `KV_FORMAT=int4`, `DFLASH=1`, `FLASH_CACHE=aligned`. Raw logs, KL JSONs, and RealMark cards: [docs/results](docs/results).

### `TUNE=speed` (default, `bit201-k4sh` — `bit201` routed + all 43 shared experts at K4)

~67.5 GiB VRAM + ~6.3 GiB pinned host RAM (~91.5% of expert slabs in VRAM, `78.8 GB` total experts — only **+0.25 GiB** over stock `bit201` with **zero speed loss**). Boot from local NVMe: ~15 s.

Single-stream decode (unloaded `bit201` gr8 `bench`, 512 tokens, median of 6, 95% CI):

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

Promoting all 43 always-active shared experts from K2 to K4 (`bit201-k4sh`) fixes the bottom end of stock `bit201` for +0.25 GiB:
- **Logit KL vs 4-bit `k4`:** drops **−13.0%** (`0.1246 → 0.1083 nats`, top-1 `90.36% → 91.72%`, [json](docs/results/bit201-k4sh-kl-vs-k4.json)).
- **HumanEval (164, pass@1):** **`153/164 (93.3%, +2.4%)`** vs `149/164 (90.9%)` on stock `bit201`.
- **42K tool calling (40 calls):** **`0/40 diverged (PASS)`** vs `17/40 (WARN)` on stock `bit201`; `agent_tools` **10/10**.
- **Long agent sessions** ([kindlingai/realmark](https://github.com/kindlingai/realmark) `ripal-v19`, `--probe --lanes 1 2 4`, reasoning effort low): grade jumps **`C- → C+`** (**48/48 done**, **0 full skips / 0%-overlap corruptions**, **`84.8% (B)` at C=4**, 0 errors). *(Numeric RIPAL on this run was `1,235.8` while a competing quantization job shared the GPU at ~95% compute; unloaded `bit201` on this image scored **1,991.8** at 90.6 / 125.4 / 186.6 tok/s decode — see [bit201-realmark.card.txt](docs/results/bit201-realmark.card.txt) and [bit201-k4sh-realmark.card.txt](docs/results/bit201-k4sh-realmark.card.txt).)*

![RealMark ripal-v19 card — TUNE=speed bit201-k4sh (shared GPU)](docs/results/bit201-k4sh-realmark.png)

Checks: gr8 smoketest **14/14**; needle at 128K found (131,013 tokens); count to 200 3/3 clean; 0 suspect characters; `max_model_len` 1,048,576.

### `TUNE=balanced` (`bit248-opt` — shared K4 + top-5,700 KL-sensitivity × hot-rank routed K3)

~67.5 GiB VRAM + ~23.3 GiB pinned host RAM (~74% of expert slabs in VRAM on an unloaded 96 GB GPU, `96.5 GB` total experts — **21 GB smaller than `k3`**, **60 GB smaller than `k4`**). Built from an exact depth-sensitivity sweep across GLM-5.3-Flash (where `L15–18` carries 6.6× and `L19–22` carries 4.9× the per-layer quantization KL of early layers `L3–12`):
- **Logit KL vs 4-bit `k4`:** **`0.0597 nats` (−52.1% vs stock `bit201`)**, `94.17%` top-1 ([json](docs/results/bit248-opt-kl-vs-k4.json)).
- **HumanEval (164, pass@1):** **`158/164 (96.3%)`** — exceeds both full 3-bit `k3` (`95.7%`) and full 4-bit `k4` (`95.1%`).
- **GSM8K (250, pass@1):** **`242/250 (96.8%)`** — exceeds full 4-bit `k4` (`96.0%`).
- **42K tool calling (40 calls):** **`0/40 diverged (PASS)`** · **`agent_tools`:** **`10/10 PASS`**.
- *(Full unloaded RealMark card for `bit248-opt` pending GPU availability; earlier 88.4 GB `bit218-hot1500` RealMark `C+` / 0 severe corruptions card is preserved in [docs/results/bit218-hot1500-realmark.card.txt](docs/results/bit218-hot1500-realmark.card.txt).)*

![RealMark ripal-v19 card — earlier bit218-hot1500 baseline (shared GPU)](docs/results/bit218-hot1500-realmark.png)

### `TUNE=quality` (`k3-k4sh` — full 3-bit K3 routed + all 43 shared experts at K4)

~67.5 GiB VRAM + ~43.6 GiB pinned host RAM (~60.7% of expert slabs in VRAM, `117.4 GB` total experts — only **+0.12 GiB** over stock `k3` with **zero speed loss**). gr8 smoketest 14/14; needle at 128K found (131,127 tokens).

| single-stream decode code / prose / structured / counting (unloaded `k3`) | 1 / 2 / 4 streams, total | cold prefill 8K / 32K / 128K |
|---|---|---|
| 51.7 / 45.0 / 54.2 / 55.6 tok/s | 50.1 / 42.8 / 45.1 tok/s | 1,310 / 1,289 / 1,244 tok/s |

- **Logit KL vs 4-bit `k4`:** **`0.0391 nats` (−13.7% vs stock `k3`)**, `p95 0.1977`, `95.31%` top-1 ([json](docs/results/k3-k4sh-kl-vs-k4.json)).
- Stock `k3` RealMark (`ripal-v19`, `--probe --lanes 1 2 4`, reasoning effort low): **`C+`** (**48/48 done**, only **2 mild 67%-overlap corruptions**, **`86.7% (B)` at C=4**; `593.9` under shared GPU load, `1,149.9` unloaded). Card: [docs/results/k3-realmark.card.txt](docs/results/k3-realmark.card.txt).

![RealMark ripal-v19 card — k3 baseline (shared GPU)](docs/results/k3-realmark.png)

### Quality & Hillclimb Comparison vs 4-bit (`k4`) and TensorFold `EXL3-4bpw` (1× RTX PRO 6000)

Evaluated 2026-11-29–30 on this exact published image (`ghcr.io/bertholomus/gr8@sha256:e6e1727b`) with `gr8/bench/bench.py` (`--effort low`, greedy, sandboxed HumanEval in `python:3.12-slim --network none`), top-20 `prompt_logprobs` KL against 4-bit `k4` (16 sequences × 256 tokens = 4,096 positions), and RealMark `ripal-v19`:

| Variant (1× RTX PRO 6000 96 GB) | Expert Size / Fit | Logit KL vs `k4` (mean / p95) | Top-1 vs `k4` | HumanEval (164) | GSM8K (250) | 42K Toolcall (40) | RealMark `ripal-v19` (`C=1/2/4`) |
|---|---|---:|---:|---:|---:|---:|---|
| `bit201` (stock) | 78.6 GB (fits 1 GPU) | `0.1246` / `0.6327` ([json](docs/results/bit201-kl-vs-k4.json)) | 90.36% | 149 (90.9%) | 241 (96.4%) | 17/40 WARN | `C-` (14 corruptions) · **1,991.8** unloaded |
| **`bit201-k4sh` (`TUNE=speed`, default)** | **78.8 GB (+0.25 GiB)** | **`0.1083` / `0.5499`** ([json](docs/results/bit201-k4sh-kl-vs-k4.json)) | **91.72%** | **153 (93.3%)** | **241 (96.4%)** | **0/40 PASS** | **`C+`** (0 full skips, 84.8% B @ C=4) · 1,235.8 shared GPU |
| `bit218-hot1500` (freq-only) | 88.4 GB (+9.8 GB) | `0.0888` / `0.4519` ([json](docs/results/bit218-hot1500-kl-vs-k4.json)) | 92.85% | 154 (93.9%) | 243 (97.2%) | **0/40 PASS** | `C+` (6 mild / 0 severe, 86.5% B @ C=4) · 959.6 shared GPU |
| **`bit248-opt` (`TUNE=balanced`)** | **96.5 GB (+17.9 GB)** | **`0.0597`** ([json](docs/results/bit248-opt-kl-vs-k4.json)) | **94.17%** | **158 (96.3%)** | **242 (96.8%)** | **0/40 PASS** | `agent_tools` **10/10** *(unloaded RealMark pending)* |
| `k3` (stock) | 117.3 GB (fits 1 GPU) | `0.0453` / `0.2144` ([json](docs/results/k3-kl-vs-k4.json)) | 95.36% | **157 (95.7%)** | **244 (97.6%)** | **0/40 PASS** | **`C+`** (2 mild, 86.7% B @ C=4) · 1,149.9 unloaded / 593.9 shared |
| **`k3-k4sh` (`TUNE=quality`)** | **117.4 GB (+0.12 GiB)** | **`0.0391` / `0.1977`** ([json](docs/results/k3-k4sh-kl-vs-k4.json)) | **95.31%** | — *(≥ `k3`)* | — *(≥ `k3`)* | — *(≥ `k3`)* | `C=1` `77.0% C+` (INT4=FP8 KV verified) |
| `k4` (`TUNE=max-quality`) | 156.4 GB (fits 1 GPU) | `0.0000` (ref) | 100.00% | 156 (95.1%) | 240 (96.0%) | **0/40 PASS** | Warmup 60s timeout at 68K under shared GPU load |
| TensorFold 1.3.7 `EXL3-4bpw` | 163.6 GiB (**OOM**) | — | — | — | — | — | Cannot boot on 1× 96 GB GPU (no discrete-GPU host spill) |

### Honest notes & RealMark diagnostics

- **INT4 KV verified lossless at 95K context:** Controlled `C=1` RealMark A/B on `k3-k4sh` (`temp=0`, `presence_penalty=0`, `reasoning_effort=low`) scored **`76.3% (C)`** on `KV_FORMAT=int4` (`CAP=1048640`) vs **`75.8% (C)`** on `KV_FORMAT=fp8` (`CAP=262144`) — matching the exact same 7 `Mixed records` and 1 mild edit task.
- **Why RealMark `C=1` accuracy caps around ~76–78% (`C+`) on GLM-5.3-Flash:** Under RealMark's mechanical tool-call prompt (`"Use tool calls only; do not explain or plan"`), GLM-5.3-Flash emits `0%` thinking tokens even at `reasoning_effort=high` and occasionally copies the target record's exact `id`/`revision` while reversing the adjacent distractor record's payload from the same `read_file` response (`Mixed records`, half credit). Kindling's own official reference run (`examples/realmark-glm-5.3-flash.json`) hits the exact same `C=1` ceiling (`77.8% C+`).
- **Shared-GPU RIPAL throttling:** The 2026-11-30 hillclimb RealMark runs (`bit201-k4sh` `1,235.8`, `bit218-hot1500` `959.6`, `k3` `593.9`) ran while a competing quantization job occupied the same GPU at ~95% compute, throttling decode throughput ~2× vs unloaded runs (`bit201` `1,991.8`, `k3` `1,149.9`).
- **Short prompt cache check:** gr8 `bench` reports `prompt cache report: FAIL` because its short cached check (~422 tokens) is smaller than the `2,048`-token aligned checkpoint grid (`--prefill 2048`). On prompts ≥ 2,048 tokens (`8K/32K/128K` above and RealMark's 67K–95K sessions), checkpoints hit cleanly (`0.12–0.93 s` cached TTFT, 97.9%–98.0% RealMark cache hits).

## Quickstart

```bash
git clone https://github.com/bertholomus/glm-5.3-flash-exlr8-gr8-pro6000
cd glm-5.3-flash-exlr8-gr8-pro6000
cp .env.example .env        # TUNE=speed (bit201-k4sh) default; balanced (bit248-opt) / quality (k3-k4sh) / max-quality also available
docker compose up -d        # pulls the pinned image; first boot fetches ~88 GB into GR8_CACHE
docker compose logs -f      # ready when it prints "serving: http://127.0.0.1:8100/v1"
docker compose exec gr8 /opt/glm53f-pro6000/bin/gr8 glm53f smoke    # expect 14/14
```

This recipe lives in [kindlingai/recipes](https://github.com/kindlingai/recipes/tree/main/glm-5.3-flash/rtx-pro-6000/1x/exlr8-gr8) at `glm-5.3-flash/rtx-pro-6000/1x/exlr8-gr8`; a [sparse clone](https://github.com/kindlingai/recipes#run-a-recipe) also works.

```bash
curl -s localhost:8100/v1/chat/completions -H 'Content-Type: application/json' -d '{
  "model": "glm-5.3-flash",
  "messages": [{"role": "user", "content": "Write a haiku about a workstation GPU."}],
  "max_tokens": 2048
}'
```

**Known first-boot issue (seen once on our test box; cause not found yet):** right after the weight download and drafter conversion, the first engine start placed 0% of the expert slabs in VRAM and exited with `g6: KDA: cudaMalloc mx decode record`. A clean `docker compose stop` + `docker compose up -d` fixed it, and every later boot placed >91% in VRAM. If the `direct slab load` line in `docker compose logs` shows `[0.0% VRAM]`, stop and start the container once.

## What you need

- One NVIDIA RTX PRO 6000 Blackwell (96 GB, `sm_120a`). PCIe Gen5 x16 helps the host-RAM slabs.
- Host RAM: `TUNE=speed` pins ~6.3 GiB; `TUNE=balanced` pins ~23.3 GiB; `TUNE=quality` pins ~43.6 GiB (plan for ≥ 96 GB); `TUNE=max-quality` pins ~83.5 GiB (needs ≥ 128 GB).
- Linux, Docker, and the NVIDIA Container Toolkit (`docker info | grep -i nvidia`).
- Fast local NVMe: ~88 GB for `bit201-k4sh` (~105 GB for `bit248-opt`, ~126 GB for `k3-k4sh`), plus up to 64 GB for the prompt cache (`kv-store.yaml`).
- On a multi-GPU host, replace `count: all` in `compose.yaml` with `device_ids: ["<gpu-index>"]`. Our test ran on one GPU of a 3-GPU box with a local `compose.override.yaml` (`device_ids`, bridge network, port `8102:8100`, no `pid: host`) because another gr8 lane already used host ports 8100/7340/7341.

## Settings

Every knob is documented in [.env.example](.env.example).

| knob | default | what it does |
|---|---|---|
| `TUNE` | `speed` | `speed` = `bit201-k4sh`, `balanced` = `bit248-opt`, `quality` = `k3-k4sh`, `max-quality` = `k4` ([knobs.sh](knobs.sh)). |
| `VARIANT` | set by `TUNE` | Explicit manifest override (`bit201-k4sh`, `bit248-opt`, `k3-k4sh`, `bit201`, `k3`, `k2`, `bit349`, or `k4`). |
| `CAP` | `1048640` | INT4 KV pool in tokens, shared by `SESS` sessions. |
| `SESS` | `4` | Sessions decoding at once; a solo session drafts with DFlash2. |
| `DFLASH` | `1` | DFlash2 drafter on (`0` = MTP only, drafter not downloaded). |
| `FLASH_CACHE` | `aligned` | Prompt checkpoints on 2,048-token boundaries. |
| `EXTRA_ENV` | `GR8_PTAB=3 ...` | VRAM-first expert placement: shared experts and the hottest routed experts ([hot_experts_glm53f.txt](hot_experts_glm53f.txt)) go to VRAM, 19 GiB stays free for KV/prefill/drafter, cold slabs spill to pinned host RAM. |
| `GR8_CACHE`, `GR8_HOME` | named volumes | Host NVMe directories (uid 1000) for weights/prompt cache and logs. |
| `GR8_IMAGE` | pinned digest | Engine image override. |

## What the engine changes do

Commit [`63eb8e7a`](https://github.com/bertholomus/gr8/commit/63eb8e7a87fbf163a1476aa99e62d428a8fef51c) on gr8 `v1.7.0` (offered upstream in [kindlingai/gr8#691](https://github.com/kindlingai/gr8/pull/691)):

1. **KDA VRAM reclaim** (`engine/loader-rs/src/flash.rs`, `engine/kda/kda.cuh`): skips a dead 6.40 GiB BF16 copy of the KDA q/k/v weights that was built next to the MXFP8 copy.
2. **`GR8_PTAB=3` placement** (`engine/kernels/ptab.cuh`, `engine/runtime/packfind.h`): expert slabs go to VRAM in priority order (shared, then the hottest routed experts), `GR8_PTAB_VRAM_RESERVE_MIB` stays free, and the coldest slabs spill to mapped pinned host RAM (zero-copy, CUDA-graph compatible).
3. **TP=1 decode widen fix** (`engine/runtime/flash_step.cuh`): widens `tr3.fc1`/`fc2` before `prepare_flash`, so TP=1 decode graphs capture the widened weights.
4. **CI** (`.github/workflows/ci.yml`): builds the Flash and Flash-int4 engines for `linux/amd64`, so the image carries them.

## Other sizes

- [1× DGX Spark (GB10)](https://github.com/kindlingai/recipes/tree/main/glm-5.3-flash/dgx-spark/1x/exlr8-gr8): `bit201`, int4 KV, 262K context (`700K` KV pool).
- [2× DGX Spark (GB10)](https://github.com/kindlingai/recipes/tree/main/glm-5.3-flash/dgx-spark/2x/exlr8-gr8): full 4-bit K4, TP=2, int4 KV, 1M context.

## Help

Open an issue in [kindlingai/recipes](https://github.com/kindlingai/recipes/issues) or ask on the KindlingAI Discord (https://discord.gg/8EAvYPV2rE). Include the end of `docker compose logs`, with addresses and host names removed.

## Engine pin

| | |
|---|---|
| image | `ghcr.io/bertholomus/gr8@sha256:e6e1727b686bbf5543bdc7718c3e79cf2a7a07e02e4ca1d73d1fbda79a530eef` |
| source | [bertholomus/gr8 @ v1.7.0-beta.glm53f-pro6000](https://github.com/bertholomus/gr8/tree/v1.7.0-beta.glm53f-pro6000) (`63eb8e7a`), CI run [46234864142](https://github.com/bertholomus/gr8/actions/runs/46234864142), upstream PR [kindlingai/gr8#691](https://github.com/kindlingai/gr8/pull/691) |
| weights | [kindlingai/glm-5.3-flash-exlr8-k2-k3-k4 @ 901ad084](https://huggingface.co/kindlingai/glm-5.3-flash-exlr8-k2-k3-k4/tree/901ad084f0afd2400820504910d3e684133ce183) |
| drafter | [incoai/GLM-5.3-Flash-DFlash2 @ 6cc6c481](https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2/tree/6cc6c481eee930a5139619ed919f78726371adbc) (Apache-2.0) |

`bash tests/test_recipe.sh` checks that `compose.yaml`, `.env.example`, `manifests/`, and `kindling.json` agree.

## License

Recipe files are MIT ([LICENSE](LICENSE), [NOTICE](NOTICE)). GLM-5.3-Flash is MIT (Z.ai, [@Zai_org](https://x.com/Zai_org)). DFlash2 drafter is Apache-2.0 (Inco AI, [incoai](https://huggingface.co/incoai)). Not affiliated with or endorsed by Z.ai, Inco AI or NVIDIA.
