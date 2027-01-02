#!/usr/bin/env python3
"""Report detected GPUs and fresh Intel load without waking discrete GPUs."""
import json
import time
from pathlib import Path


def _read_int(path: Path) -> int | None:
    try:
        return int(path.read_text().strip())
    except (OSError, ValueError):
        return None


def _intel_sysfs_load(card: Path) -> float:
    """Estimate Intel iGPU utilization from active frequency (no root, never wakes dGPU)."""
    act = _read_int(card / "gt_act_freq_mhz")
    if act is None:
        return -1.0
    if act <= 0:
        return 0.0
    rpn = _read_int(card / "gt_RPn_freq_mhz") or _read_int(card / "gt_min_freq_mhz") or 0
    rp0 = _read_int(card / "gt_RP0_freq_mhz") or _read_int(card / "gt_max_freq_mhz") or 0
    if rp0 <= rpn:
        return 0.0
    if act <= rpn:
        return 0.0
    return round(max(0.0, min(100.0, (act - rpn) / (rp0 - rpn) * 100.0)), 1)


def read_sample(drm=Path('/sys/class/drm'), state=Path('/run/mephistoos-gpu-intel/state'), now=None):
    cards = []
    intel_card = None
    for path in sorted(drm.glob('card[0-9]*')):
        if not path.name[4:].isdigit():
            continue
        try:
            vendor = (path / 'device/vendor').read_text().strip().lower()
            cards.append(vendor)
            if vendor == '0x8086' and intel_card is None:
                intel_card = path
        except OSError:
            continue
    load = -1.0
    try:
        value, timestamp = state.read_text().split()
        value, timestamp = float(value), int(timestamp)
        if 0 <= (time.time() if now is None else now) - timestamp <= 10 and 0 <= value <= 100:
            load = value
    except (OSError, ValueError):
        pass
    if load < 0 and intel_card is not None:
        load = _intel_sysfs_load(intel_card)
    return {'intel': '0x8086' in cards, 'count': len(cards), 'load': load}


if __name__ == '__main__':
    while True:
        print(json.dumps(read_sample()), flush=True)
        time.sleep(5)
