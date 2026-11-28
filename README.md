# AdaptFIR2D

## 1. Project Overview

AdaptFIR2D is an FPGA-based 2D adaptive image denoising project using the Least Mean Squares (LMS) algorithm and its variants. The **Direct Form LMS (DF-LMS)** implementation is the current RTL development stage and serves as the hardware foundation for the overall project.

Current configuration:

- **Image size:** 256 × 256 pixels
- **Filter kernel:** 3 × 3
- **Noise model:** Additive White Gaussian Noise (AWGN)
- **Noise variance:** 0.01 (σ²)
- **Step size:** μ = 2⁻²⁰
- **Pixel format:** 8-bit grayscale

*Noise is added to the normalized grayscale image (pixel range [0, 1]).*

## 2. Repository Hierarchy

```text
AdaptFIR2D/
├── rtl/          # RTL design source files
├── tb/           # Testbench files
├── sim/          # Simulation scripts and test data
├── matlab/       # MATLAB reference models and evaluation
├── sw/           # Software applications and drivers
├── fpga/         # FPGA project files and hardware platform
├── scripts/      # Build, simulation, and automation scripts
├── constraints/  # FPGA timing and pin constraints
├── docs/         # Project documentation
├── img/          # Images
├── README.md     # Project overview
└── .gitignore    
```

## 3. System Architecture

### Block Diagram

![DF-LMS Block Diagram](img/df_block.png)

The block diagram illustrates the two main processing components: **Kernel Extraction** and **FIR Filter**.

### Top-Level Architecture

![DF-LMS Top-Level Architecture](img/df_top.png)

The top-level architecture consists of two submodules `kernel_extract` and `df_lms` and their interconnecting signals.

## 4. Latest Results

The following image shows the latest filtered result and its corresponding MSE obtained from the current DF-LMS implementation.

![Filtering results and MSE](img/df_result.png)

*This design is still under development...*
