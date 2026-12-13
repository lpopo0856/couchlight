# Contributing

Use a small branch per change. Run `pwsh -NoProfile -File ./tests/Test.ps1` on Windows. Add fixture-based tests for parsing, device selection and restoration. Use synthetic examples only. Do not commit a real Sunshine log, audio profile or monitor ID.

Changes affecting windows, audio or startup should include the relevant [manual checks](docs/TESTING.md). Report unsupported hardware and cases where rollback needs manual work. Keep automatic focus optional.

Contributions are submitted under the project's license, the GNU General Public License version 3 or later (GPL-3.0-or-later). Only contribute code you can license under those terms. New source files start with `SPDX-License-Identifier: GPL-3.0-or-later`.
