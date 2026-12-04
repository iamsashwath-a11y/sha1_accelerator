# Physical-design reports

These selected reports correspond to the same OpenLane run as `../sha1_accelerator.gds`: `RUN_2026.10.24_09.13.43` (SKY130, `sky130_fd_sc_hd`). They are copied from the run's `reports` directory.

- `metrics.csv`: machine-generated flow metrics.
- `manufacturability.rpt`: Magic DRC, LVS, and antenna summaries.
- `signoff/31-rcx_sta.summary.rpt`: final signoff timing summary.
- `signoff/31-rcx_sta.power.rpt`: typical-corner power estimate.
- `signoff/31-rcx_sta.checks.rpt`: detailed timing checks.
- `signoff/drc.rpt` and `signoff/39-sha1_accelerator.lvs.rpt`: physical-rule and LVS reports.
- `signoff/41-antenna_violators.rpt`: antenna check details.

The reports are tool estimates/checks from this run, not measurements from fabricated silicon. `metrics.csv` reports WNS as -15.04 ns, while the final signoff timing summary reports 2.56 ns worst setup slack and 0.29 ns worst hold slack. This discrepancy should be investigated before presenting a single timing-closure claim. The manufacturability summary reports 0 Magic DRC violations and clean LVS, and separately reports 26 pin and 25 net antenna violations.
