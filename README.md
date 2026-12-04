# ECG Anomaly Detection on FPGA

Final year project (B.E. EEE, SSN College of Engineering, April 2026): a hardware Mahalanobis-distance classifier that flags anomalous heartbeats from RR-interval and QRS-width features. Built in Vivado with IEEE-754 single-precision floating-point IP, targeting a Spartan-7 XC7S50 at 100 MHz.

## Results

| Metric | Value |
|---|---|
| Target device | Xilinx Spartan-7 XC7S50CSGA324-1 (Boolean board constraints) |
| Clock | 100 MHz |
| Arithmetic | IEEE-754 single precision (Vivado Floating-Point IP) |
| Latency | 63 clock cycles = 0.63 µs per feature vector (deterministic) |
| LUT utilization | 5% |
| DSP utilization | 16.7% |

The FPGA does not acquire live ECG. It classifies RR/QRS feature vectors derived from the MIT-BIH Arrhythmia Database.

## Algorithm

Each heartbeat is a 2-D vector **x** = (RR interval, QRS width). Its distance from the normal-beat baseline is

$$D = \sqrt{(\mathbf{x}-\boldsymbol{\mu})^{T}\,\Sigma^{-1}\,(\mathbf{x}-\boldsymbol{\mu})}$$

where **μ** is the mean vector and **Σ⁻¹** the inverse covariance matrix of normal beats. Unlike Euclidean distance, this accounts for the different scales of RR and QRS and for the correlation between them.

For the 2-D case, with Σ⁻¹ = [[a, b], [b, c]] and deviations d = (x − μ):

$$D^{2} = a\,d_{RR}^{2} + 2b\,d_{RR}\,d_{QRS} + c\,d_{QRS}^{2}$$

A beat is flagged anomalous when D exceeds the chi-square threshold for 2 degrees of freedom at 95% confidence:

$$D > \sqrt{\chi^{2}_{2,\,0.95}} = \sqrt{5.991} \approx 2.4477$$

The mean vector, inverse covariance and threshold are precomputed offline and loaded into the design as IEEE-754 constants.

## Hardware pipeline

```mermaid
flowchart LR
    A["RR_in, QRS_in<br/>(FP32)"] --> B["Subtractors<br/>x - mu"]
    B --> C["Multipliers<br/>Sigma^-1 (x - mu)"]
    C --> D["Adders<br/>quadratic form D²"]
    D --> E["Square root<br/>D"]
    E --> F["Comparator<br/>D > threshold"]
    F --> G["anomaly flag<br/>(LED)"]
```

- Block design: `correctmahala_design` (Floating-Point IP for subtract, multiply, add, square root, compare; Clocking Wizard for the 100 MHz clock; AXI-Stream handshaking between stages)
- Top module: `top_boolean.v` (port mapping to the board)
- Constraints: `Boolean_master.xdc`

## Repository structure

```
src/            top_boolean.v and the block design (correctmahala_design)
tb/             testbenc_mahalanobis.v (testbench) and ecg_vectors_small.txt (sample RR/QRS input pairs)
constraints/    Boolean_master.xdc
scripts/        rebuild_project.tcl (recreates the Vivado project)
```

## Rebuild the Vivado project

Tested with Vivado 2025.1. From a folder where the project should be created:

```
vivado -mode batch -source <repo>/scripts/rebuild_project.tcl -tclargs --origin_dir <repo>/scripts
```

Or in the Vivado Tcl shell:

```
cd <folder for the new project>
set origin_dir_loc <repo>/scripts
source <repo>/scripts/rebuild_project.tcl
```

This creates `FYP_3` with the sources, testbench, constraints and block design.

## Simulation

The testbench (`testbench_mahalanobis`) runs a 100 MHz clock and drives RR/QRS pairs read from `tb/ecg_vectors_small.txt` (one pair per line, exported by the Python pipeline) into the design. If the simulator cannot find the file, set the path in the testbench's `$fopen` call to its location. It loads these precomputed constants:

| Constant | Hex (FP32) | Value |
|---|---|---|
| mean RR | `0x442D76F3` | ≈ 693.86 |
| mean QRS | `0x426756D3` | ≈ 57.83 |
| threshold | `0x401CA96D` | ≈ 2.4478 |

For each sample it pulses `start_valid`, waits for the pipeline, then prints whether the beat was classified normal or anomalous.

## Software side

Python/MATLAB preprocessing (0.5–40 Hz band-pass, R-peak detection, RR and QRS-width extraction from MIT-BIH, mean/covariance and chi-square threshold computation) was done by my teammates; this repo contains the hardware design.

## Team

- **Supraja Venkatesan**: FPGA design and implementation: formulation of the Mahalanobis hardware design, Vivado block design, top-level module, testbench, constraints, synthesis and implementation
- **Rakshana Sivakumar**, **Rithvikha V**: Python/MATLAB signal processing and feature extraction pipeline

## Data

ECG features come from the [MIT-BIH Arrhythmia Database](https://physionet.org/content/mitdb/) on PhysioNet. The dataset is not included in this repo.
