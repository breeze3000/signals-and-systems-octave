# 信号系统 × FH8626 实验源码（Octave / PC 端路径 A）

[![Run Octave Experiments](https://github.com/breeze3000/signals-and-systems-octave/actions/workflows/octave.yml/badge.svg)](https://github.com/breeze3000/signals-and-systems-octave/actions/workflows/octave.yml)

对应《信号系统与FH8626实验实施手册》第 1–10 章的实践环节。全部为纯 Octave 核心语法，不依赖任何工具箱（image / signal / statistics 均不需要），可直接在 GNU Octave 4.4 及以上运行；语法同时兼容 MATLAB（脚本内局部函数需 MATLAB R2016b+）。

## 一、运行方式

```bash
# 克隆仓库
git clone https://github.com/breeze3000/signals-and-systems-octave.git
cd signals-and-systems-octave

# 单个实验
octave exp01_bandwidth.m

# 全部串行（本机实测约 21 秒）
octave run_all.m
```

运行前无需预置数据，所有测试图、噪声、视频序列均由脚本内部合成。图片统一输出到运行目录下的 `out/` 子目录（首次运行自动创建）。

### Windows 下的出图要点（已实测）

- 用 **GUI 版 `octave.exe`** 运行，不要用 `octave-cli.exe`。脚本开头已统一设置 `graphics_toolkit('qt')`（置于 `try/catch` 中），qt 后端支持 `figure('visible','off')` 的离屏 `print`；`octave-cli` 下 qt 不可用，会退回 fltk 并报 `print: rendering with fltk toolkit requires visible figure`，导致图片无法保存。
- 命令示例（Octave 11.3.0，安装在 D 盘）：

```powershell
cd <源码目录>
& "D:\GNU Octave\Octave-11.3.0\mingw64\bin\octave.exe" --no-gui --quiet run_all.m
```

- 本仓库已实测：10 个实验全部运行通过，`out/` 生成 10 张 PNG（合计约 0.87 MB），单轮总耗时约 21 s。

### Linux / CI 下的出图要点

无 X 显示的环境（容器、CI）需用 `xvfb-run` 提供虚拟显示，qt 后端才能离屏 `print`：

```bash
xvfb-run -a octave --no-gui --quiet --eval "run('run_all.m')"
```

## 二、在线运行（浏览器内即可完成，无需本地装环境）

四种方式，按需要运行的粒度选：

| 方式 | 适用场景 | 入口 | 前置条件 |
|---|---|---|---|
| GitHub Actions（单实验） | 只跑某一个实验，看日志与效果图 | 仓库页 Actions → `Run Octave Experiments` → **Run workflow** → `experiment` 下拉选 `exp01`…`exp10` 或 `all` | 无 |
| GitHub Codespaces | 想改参数、逐行调试、交互式运行 | 仓库页 **Code** → **Codespaces** → **Create codespace on main** | 无，容器已自动装好 Octave 与字体 |
| Binder | 零配置，直接开浏览器终端 | `https://mybinder.org/v2/gh/breeze3000/signals-and-systems-octave/main` | 无，仓库已公开 |
| **Google Colab** | 独立于 GitHub 的第二备份入口，跑完直接看/下载全部效果图 | `https://colab.research.google.com/github/breeze3000/signals-and-systems-octave/blob/main/octave_colab.ipynb` | Google 账号；国内需代理 |

### 1. GitHub Actions 单实验运行

Actions 页 → 左侧选 `Run Octave Experiments` → 右上角 **Run workflow**：

- `experiment` 选 `exp06`，只运行 `exp06_diff_motion.m`，产物为 `figures-exp06` 与 `log-exp06`；
- 选 `all`，10 个实验**各起一个独立作业并行**运行，同时额外串行跑一次 `run_all.m` 做整体回归。

产物（Artifacts）在运行详情页底部下载，其中的 PNG 即该实验效果图。

### 2. GitHub Codespaces 交互运行

打开 Codespace 后终端已位于仓库根目录（容器无显示服务，出图必须套 `xvfb-run`）：

```bash
# 单个实验
xvfb-run -a octave --no-gui --quiet exp06_diff_motion.m

# 全部串行
xvfb-run -a octave --no-gui --quiet run_all.m

# 交互式改参数调试
xvfb-run -a octave --no-gui --persist
```

运行后 `out/` 下生成 PNG，可在左侧文件树直接点开预览。`.devcontainer/devcontainer.json` 由 `apt.txt` 在容器创建时自动安装 `octave / xvfb / 字体`，首次启动约 1–2 分钟。

### 3. Binder

浏览器直接打开（仓库已公开，无需登录）：

```
https://mybinder.org/v2/gh/breeze3000/signals-and-systems-octave/main
```

进入后 **New → Terminal**：

```bash
xvfb-run -a octave --no-gui --quiet --eval "run('exp01_bandwidth.m')"
ls -l out/
```

首次构建约 3–5 分钟，之后走缓存秒开。

> 仓库已公开，以上三种方式均可直接使用，无需本地环境与账号授权。

## 三、脚本与章节对应

| 脚本 | 章节 | 主题 | 关键输出指标 | 效果图 |
|---|---|---|---|---|
| exp01_bandwidth.m | 第1章 | 采样定理与 MIPI 带宽核算 | 三档 Sensor 像素率/接口带宽、64MB DDR2 可存帧数、欠采样混叠频率与重建误差 | [exp01](figures/exp01_sampling.png) |
| exp02_denoise_tradeoff.m | 第2章 | 卷积与 ISP 降噪权衡 | 均值/高斯/双边滤波的 σ_flat 与细节能量双曲线、时域平均拖影长度 | [exp02](figures/exp02_denoise.png) |
| exp03_flicker_fft.m | 第3章 | 频域分析与工频闪烁抑制 | 100Hz 调制在 30fps 下的 10Hz 拍频、曝光时间 sinc 抑制表与零点位置 | [exp03](figures/exp03_flicker.png) |
| exp04_dct_energy.m | 第4章 | 正交变换与能量集中 | 8×8 DCT 正交性、低频能量占比、QP 扫描的码率倍数与 QP+6 码率减半验证 | [exp04](figures/exp04_dct.png) |
| exp05_quantization.m | 第5章 | 量化噪声与模型 INT8 量化 | 6.02b+1.76 实测偏差、dither 对谐波失真的抑制、per-tensor/per-channel/QAT 的权重 SNR | [exp05](figures/exp05_quant.png) |
| exp06_diff_motion.m | 第6章 | 一阶差分与 AOV 运动检测 | H(z)=1−z⁻¹ 幅频响应、孔径效应漏检表、帧差阈值 ROC、AOV 水线唤醒决策 | [exp06](figures/exp06_motion.png) |
| exp07_resample_alias.m | 第7章 | 重采样与抗混叠 | 1D/2D 降采样混叠谱、摩尔纹强度、缩放后小目标对比度与 SNR 变化 | [exp07](figures/exp07_resample.png) |
| exp08_correlation_me.m | 第8章 | 互相关与运动估计 | 全搜索 1089 次/块 vs 三步搜索 27 次/块、整帧 MV 场、SAD/SSD/NCC 对比 | [exp08](figures/exp08_motion_est.png) |
| exp09_rate_control.m | 第9章 | 反馈控制与码率控制 | CBR 与固定 QP VBR 的码率标准差对比、150s 扰动响应与恢复时间、KP 稳定性扫描 | [exp09](figures/exp09_rate_control.png) |
| exp10_noise_model.m | 第10章 | 随机信号与噪声抑制 | σ²=Kμ+σ_read² 拟合还原、自适应与固定降噪对比、FPN 与坏点校正、多帧平均增益 | [exp10](figures/exp10_noise.png) |

`figures/` 下的 10 张 PNG 为 Windows 平台实跑产物，可直接用于实验报告；每次本地或 CI 运行都会在 `out/` 重新生成同名图片。

## 四、GitHub Actions 自动运行

仓库内置 `.github/workflows/octave.yml`，在 push / pull request 到 `main` 以及手动触发时自动执行：

1. 在 `ubuntu-latest` 上安装 `octave` 与 `xvfb`；
2. 打印可用绘图后端，确认 qt 可用；
3. `xvfb-run` 下执行 `run_all.m`，并保留完整日志；
4. 校验 `out/*.png` 数量不少于 10 张，不足则作业失败（因 `run_all.m` 内部对单脚本异常做了 `catch`，必须靠出图数量做门禁）；
5. 上传 `octave-figures`（10 张 PNG）与 `octave-log`（运行日志）两个 artifact。

本地复现同等流程：

```bash
xvfb-run -a octave --no-gui --quiet --eval "run('run_all.m')"
ls out/*.png
```

## 五、与硬件侧（路径 B）的衔接

每个脚本末尾的 `printf` 都给出对应的板端实测项，例如：

- exp01：用 `media-ctl -p` / SDK 打印的实际像素率核对带宽核算表。
- exp03：50Hz 光源下录流，导出每帧 Y 均值序列，与本脚本的拍频结果比对。
- exp06：AOV 配置 `make appconfig` → `./gznbg.sh 1 case32005.nbg` → 烧写后观察唤醒水线与 MD 输出。
- exp08：对实际码流用 `ffmpeg -debug mv` 导出运动矢量，与全搜索/三步搜索的 MV 场对照。
- exp09：按 1 秒窗口统计实际码流瞬时码率，与 CBR 闭环曲线对比恢复时间。
- exp10：遮挡镜头拍 30 帧自建 FPN 标定表（原厂 IQ 参数属 NDA 资料，公开渠道不可得）。

## 六、注意事项

1. 全部脚本不使用 `padarray`、`imfilter`、`fspecial`、`medfilt2`、`dct2`、`psnr`、`ssim` 等工具箱函数，相关算子均以独立函数文件实现，便于逐行对照算法原理。函数文件按所属实验加前缀命名（如 `p02_bilateral.m`、`p10_gauss_kernel.m`），因为不同实验用到的同名算子签名不同（例如 `gauss_kernel` 在 exp02 是 `(n, sigma)`、在 exp10 是 `(sigma)`），加前缀可避免运行目录内互相遮蔽。**运行脚本时请保持 `out/` 与全部 `pNN_*.m` 文件在同一目录。**
   另注：Octave 中经 `run()` 执行的脚本不会加载脚本文件内定义的局部函数，故所有算子必须留在独立文件中，不能写回脚本末尾。
2. exp08 的整帧运动估计为逐块全搜索（16×16 块、±8 搜索窗），在 128×128 图上约需 10–20 秒，属正常。
3. 随机数种子已在各脚本内固定（`randn('state', …)` / `rand('state', …)`），重复运行结果可复现，便于实验报告截图与数据比对。
4. exp10 的高亮端（μ 接近 255）因饱和截断会使实测方差略低于理论值，脚本已给出提示，判读时不要归因于模型失效。

## 七、目录结构

```
signals-and-systems-octave/
├── .github/workflows/octave.yml   # CI：可选单实验 / 全量运行（Ubuntu + Octave + xvfb）
├── .devcontainer/devcontainer.json # Codespaces 配置：自动装 Octave、xvfb、中文字体
├── apt.txt                        # 在线环境依赖清单（Codespaces / Binder 共用）
├── octave_colab.ipynb             # Google Colab 第二备份入口（装 Octave → 跑 10 实验 → 下载图）
├── run_all.m                      # 串行运行 10 个实验脚本
├── exp01_bandwidth.m … exp10_noise_model.m   # 第 1–10 章实验主脚本
├── p01_*.m … p10_*.m              # 24 个独立算子函数（按实验编号加前缀）
├── figures/                       # 10 张实跑效果图（Windows 平台）
└── out/                           # 运行时自动生成的绘图输出（已 .gitignore）
```

### 4. Google Colab 第二备份入口（独立于 GitHub 基础设施）

Binder 的前端静态资源在部分网络下加载极慢（实测单块 JS 需 180–250 s，页面长时间白屏），因此补一条不依赖 GitHub 运行基础设施、也不依赖本地环境的通道：Google Colab 用境外云端算力安装 Octave 并直接跑通全部实验。

1. 浏览器打开 `https://colab.research.google.com/github/breeze3000/signals-and-systems-octave/blob/main/octave_colab.ipynb`，用 Google 账号登录；
2. 菜单 **代码执行程序 → 全部运行**（或按顺序逐个运行单元格）；
3. 依次完成：安装 `octave / xvfb / 字体` → 克隆仓库 → `xvfb-run` 跑 `run_all.m` → 展示 `out/` 全部 PNG → 打包下载 `octave-figures.zip`。

仓库根目录的 `octave_colab.ipynb` 即该 Notebook 源文件，改动后推回 `main` 即同步生效。依赖与 CI、Codespaces、`apt.txt` 完全一致。

> 说明：Colab 容器同样没有 X 显示服务，**必须**套 `xvfb-run`；单个实验可自行加单元格执行 `xvfb-run -a octave --no-gui --quiet exp06_diff_motion.m`。
