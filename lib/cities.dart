/// Manual city choices for first-install location setup (2026-12-22).
/// GPS is offered first; these cover users who decline GPS or whose
/// GPS fails, so prayer times are never silently wrong. Coordinates
/// are city centres (public geographic facts).
class QubaCity {
  const QubaCity(this.name, this.lat, this.lng);
  final String name;
  final double lat;
  final double lng;
}

const List<QubaCity> qubaCities = [
  QubaCity('Herat', 34.3529, 62.2040),
  QubaCity('Kabul', 34.5553, 69.2075),
  QubaCity('Kandahar', 31.6133, 65.7101),
  QubaCity('Mazar-e Sharif', 36.7090, 67.1109),
  QubaCity('Jalalabad', 34.4340, 70.4477),
  QubaCity('Kunduz', 36.7286, 68.8681),
  QubaCity('Ghazni', 33.5451, 68.4174),
  QubaCity('Bamyan', 34.8210, 67.8270),
  QubaCity('Lashkargah', 31.5833, 64.3667),
  QubaCity('Taloqan', 36.7361, 69.5345),
  QubaCity('Makkah', 21.4225, 39.8262),
  QubaCity('Madinah', 24.4672, 39.6111),
  QubaCity('Dubai', 25.2048, 55.2708),
  QubaCity('Islamabad', 33.7294, 73.0931),
  QubaCity('Karachi', 24.8608, 67.0011),
  QubaCity('Lahore', 31.5204, 74.3587),
  QubaCity('Tehran', 35.6892, 51.3890),
  QubaCity('Mashhad', 36.2605, 59.6168),
  QubaCity('Istanbul', 41.0082, 28.9784),
  QubaCity('London', 51.5074, -0.1278),
  QubaCity('New York', 40.7128, -74.0060),
];
