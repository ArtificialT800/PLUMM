const List<String> _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String monthName(int month) => _months[month - 1];

String greetingForHour(int hour) {
  if (hour < 12) return 'GOOD MORNING';
  if (hour < 17) return 'GOOD AFTERNOON';
  if (hour < 21) return 'GOOD EVENING';
  return 'GOOD NIGHT';
}

String peakHourLabel(int hour) {
  if (hour >= 5 && hour < 12) return 'Morning Listener';    
  if (hour >= 12 && hour < 17) return 'Afternoon Listener';
  if (hour >= 17 && hour < 21) return 'Evening Listener';
  return 'Night Owl';
}

String peakHourDescription(int hour) {
  if (hour >= 5 && hour < 12) return 'You love starting your day with music!';
  if (hour >= 12 && hour < 17) return 'Music keeps your afternoons going!';
  if (hour >= 17 && hour < 21) return 'Your evenings are always soundtracked!';
  return 'You come alive when the world goes quiet!';
}