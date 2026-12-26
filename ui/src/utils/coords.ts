import type { EditParams } from '../api/types';

function outOfChina(lat: number, lon: number): boolean {
  return lon < 72.004 || lon > 137.8347 || lat < 0.8293 || lat > 55.8271;
}

function transformLat(x: number, y: number): number {
  let ret =
    -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * Math.sqrt(Math.abs(x));
  ret += ((20.0 * Math.sin(6.0 * x * Math.PI) + 20.0 * Math.sin(2.0 * x * Math.PI)) * 2.0) / 3.0;
  ret += ((20.0 * Math.sin(y * Math.PI) + 40.0 * Math.sin((y / 3.0) * Math.PI)) * 2.0) / 3.0;
  ret +=
    ((160.0 * Math.sin((y / 12.0) * Math.PI) + 320 * Math.sin((y * Math.PI) / 30.0)) * 2.0) / 3.0;
  return ret;
}

function transformLon(x: number, y: number): number {
  let ret =
    300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * Math.sqrt(Math.abs(x));
  ret += ((20.0 * Math.sin(6.0 * x * Math.PI) + 20.0 * Math.sin(2.0 * x * Math.PI)) * 2.0) / 3.0;
  ret += ((20.0 * Math.sin(x * Math.PI) + 40.0 * Math.sin((x / 3.0) * Math.PI)) * 2.0) / 3.0;
  ret +=
    ((150.0 * Math.sin((x / 12.0) * Math.PI) + 300.0 * Math.sin((x / 30.0) * Math.PI)) * 2.0) / 3.0;
  return ret;
}

export function wgs84ToGcj02(lat: number, lon: number): [number, number] {
  if (outOfChina(lat, lon)) return [lat, lon];
  const a = 6378245.0;
  const ee = 0.00669342162296594323;
  let dLat = transformLat(lon - 105.0, lat - 35.0);
  let dLon = transformLon(lon - 105.0, lat - 35.0);
  const radLat = (lat / 180.0) * Math.PI;
  let magic = Math.sin(radLat);
  magic = 1 - ee * magic * magic;
  const sqrtMagic = Math.sqrt(magic);
  dLat = (dLat * 180.0) / (((a * (1 - ee)) / (magic * sqrtMagic)) * Math.PI);
  dLon = (dLon * 180.0) / ((a / sqrtMagic) * Math.cos(radLat) * Math.PI);
  return [lat + dLat, lon + dLon];
}

export function buildCssFilter(p?: EditParams | null): string {
  if (!p) return 'none';
  let b = 1 + (p.brightness + p.exposure * 0.8 + p.shadows * 0.25 - p.highlights * 0.12) / 100;
  let c = 1 + (p.contrast + p.sharpness * 0.18) / 100;
  let s = 1 + p.saturation / 100;
  let sep = p.warmth > 0 ? (p.warmth / 100) * 0.45 : 0;
  let hue = p.warmth < 0 ? p.warmth * 0.35 : 0;
  let gray = 0;

  switch (p.filter) {
    case 'vivid':
      c *= 1.12;
      s *= 1.28;
      break;
    case 'film':
      c *= 1.06;
      s *= 0.92;
      sep = Math.max(sep, 0.18);
      break;
    case 'warm':
      b *= 1.04;
      sep = Math.max(sep, 0.28);
      break;
    case 'cool':
      c *= 1.05;
      hue -= 14;
      s *= 0.94;
      break;
    case 'bw':
      gray = 1;
      c *= 1.12;
      break;
    case 'fade':
      c *= 0.86;
      b *= 1.06;
      s *= 0.8;
      break;
    default:
      break;
  }

  return `brightness(${Math.max(0.2, b).toFixed(2)}) contrast(${Math.max(0.2, c).toFixed(2)}) saturate(${Math.max(0, s).toFixed(2)}) sepia(${sep.toFixed(2)}) hue-rotate(${hue.toFixed(1)}deg) grayscale(${gray})`;
}
