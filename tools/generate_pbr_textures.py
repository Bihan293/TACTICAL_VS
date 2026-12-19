#!/usr/bin/env python3
"""Generate seamless 512x512 PBR albedo + normal maps for the greybox palette.

Uses only the Python standard library so textures are reproducible anywhere.
Run from the project root: python3 tools/generate_pbr_textures.py
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path

SIZE = 512
OUTPUT_DIR = Path("assets/textures/environment")


def hash_unit(ix: int, iy: int, seed: int) -> float:
    """Deterministic hash in [0, 1)."""
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695040888963407) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n ^= n >> 16
    return (n & 0xFFFFFF) / 16777216.0


def smoothstep(value: float) -> float:
    return value * value * (3.0 - 2.0 * value)


def tile_value_noise(u: float, v: float, period: int, seed: int) -> float:
    """Periodic value noise so the resulting texture tiles seamlessly."""
    x = u * period
    y = v * period
    x0 = math.floor(x)
    y0 = math.floor(y)
    fx = smoothstep(x - x0)
    fy = smoothstep(y - y0)
    ix0 = x0 % period
    iy0 = y0 % period
    ix1 = (x0 + 1) % period
    iy1 = (y0 + 1) % period
    a = hash_unit(ix0, iy0, seed)
    b = hash_unit(ix1, iy0, seed)
    c = hash_unit(ix0, iy1, seed)
    d = hash_unit(ix1, iy1, seed)
    top = a + (b - a) * fx
    bottom = c + (d - c) * fx
    return top + (bottom - top) * fy


def tile_fbm(u: float, v: float, periods: tuple[int, ...], seed: int) -> float:
    total = 0.0
    weight_sum = 0.0
    weight = 1.0
    for index, period in enumerate(periods):
        total += tile_value_noise(u, v, period, seed + index * 101) * weight
        weight_sum += weight
        weight *= 0.55
    return total / weight_sum


def write_png(path: Path, width: int, height: int, rows: list[bytearray]) -> None:
    def chunk(kind: bytes, payload: bytes) -> bytes:
        raw = kind + payload
        return struct.pack(">I", len(payload)) + raw + struct.pack(">I", zlib.crc32(raw) & 0xFFFFFFFF)

    raw_data = bytearray()
    for row in rows:
        raw_data.append(0)
        raw_data.extend(row)
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(raw_data), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def clamp_byte(value: float) -> int:
    return max(0, min(255, int(round(value * 255.0))))


def height_to_normal(height: list[float], strength: float) -> list[bytearray]:
    rows: list[bytearray] = []
    for y in range(SIZE):
        row = bytearray()
        y_prev = (y - 1) % SIZE
        y_next = (y + 1) % SIZE
        for x in range(SIZE):
            x_prev = (x - 1) % SIZE
            x_next = (x + 1) % SIZE
            dx = (height[y * SIZE + x_next] - height[y * SIZE + x_prev]) * strength
            dy = (height[y_next * SIZE + x] - height[y_prev * SIZE + x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv_len = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            row.extend(
                (
                    clamp_byte(nx * inv_len * 0.5 + 0.5),
                    clamp_byte(ny * inv_len * 0.5 + 0.5),
                    clamp_byte(nz * inv_len * 0.5 + 0.5),
                )
            )
        rows.append(row)
    return rows


def save_set(name: str, albedo: list[bytearray], height: list[float], normal_strength: float) -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    write_png(OUTPUT_DIR / f"{name}_albedo.png", SIZE, SIZE, albedo)
    write_png(OUTPUT_DIR / f"{name}_normal.png", SIZE, SIZE, height_to_normal(height, normal_strength))
    print(f"wrote {name}_albedo.png and {name}_normal.png")


def generate_concrete() -> None:
    albedo: list[bytearray] = []
    height = [0.0] * (SIZE * SIZE)
    for y in range(SIZE):
        v = y / SIZE
        row = bytearray()
        for x in range(SIZE):
            u = x / SIZE
            coarse = tile_fbm(u, v, (3, 6, 12, 24), 11)
            fine = tile_fbm(u, v, (48, 96, 192), 47)
            ridge = abs(tile_fbm(u, v, (5, 10, 20), 83) - 0.5)
            crack = max(0.0, 1.0 - ridge / 0.028)
            pore_field = tile_value_noise(u, v, 128, 131)
            pore = 1.0 if pore_field > 0.90 else 0.0
            stain = tile_fbm(u, v, (2, 4, 8), 173)

            value = 0.84 + (coarse - 0.5) * 0.20 + (fine - 0.5) * 0.10
            value -= crack * 0.34 + pore * 0.16 + (stain - 0.5) * 0.12
            warm = (coarse - 0.5) * 0.035
            row.extend(
                (
                    clamp_byte(value + warm),
                    clamp_byte(value + warm * 0.4),
                    clamp_byte(value - warm * 0.8),
                )
            )
            height[y * SIZE + x] = coarse * 0.45 + fine * 0.35 - crack * 0.6 - pore * 0.35
        albedo.append(row)
    save_set("concrete", albedo, height, 7.0)


def generate_asphalt() -> None:
    albedo: list[bytearray] = []
    height = [0.0] * (SIZE * SIZE)
    for y in range(SIZE):
        v = y / SIZE
        row = bytearray()
        for x in range(SIZE):
            u = x / SIZE
            coarse = tile_fbm(u, v, (3, 6, 12), 211)
            medium = tile_fbm(u, v, (24, 48, 96), 233)
            grit = tile_value_noise(u, v, 256, 251)
            stone = 1.0 if tile_value_noise(u, v, 192, 277) > 0.82 else 0.0
            value = 0.64 + (coarse - 0.5) * 0.16 + (medium - 0.5) * 0.18 + (grit - 0.5) * 0.16
            value += stone * 0.20
            row.extend((clamp_byte(value * 0.97), clamp_byte(value * 0.99), clamp_byte(value * 1.03)))
            height[y * SIZE + x] = coarse * 0.25 + medium * 0.35 + grit * 0.30 + stone * 0.25
        albedo.append(row)
    save_set("asphalt", albedo, height, 5.0)


def generate_metal() -> None:
    albedo: list[bytearray] = []
    height = [0.0] * (SIZE * SIZE)
    for y in range(SIZE):
        v = y / SIZE
        row = bytearray()
        for x in range(SIZE):
            u = x / SIZE
            dent = tile_fbm(u, v, (3, 6, 12), 307)
            brushed = tile_fbm(u * 1.0, v, (32, 64), 331)
            # Stretch noise along U for rolled-steel brushing.
            brush = tile_value_noise(u, v, 64, 337)
            scratch_field = tile_fbm(u * 0.5, v, (8, 16, 32), 353)
            scratch = max(0.0, 1.0 - abs(scratch_field - 0.5) / 0.012)
            grime = tile_fbm(u, v, (4, 8, 16), 389)
            value = 0.86 + (dent - 0.5) * 0.12 + (brushed - 0.5) * 0.06 + (brush - 0.5) * 0.10
            value -= scratch * 0.18 + max(0.0, grime - 0.58) * 0.22
            row.extend((clamp_byte(value), clamp_byte(value * 0.995), clamp_byte(value * 0.985)))
            height[y * SIZE + x] = dent * 0.45 + brushed * 0.25 + brush * 0.20 - scratch * 0.5
        albedo.append(row)
    save_set("metal", albedo, height, 4.0)


def main() -> None:
    generate_concrete()
    generate_asphalt()
    generate_metal()


if __name__ == "__main__":
    main()
