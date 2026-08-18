class AppSettings {
  final double dailyBudget;
  final double monthlyBudget;

  const AppSettings({
    this.dailyBudget = 500,
    this.monthlyBudget = 15000,
  });

  AppSettings copyWith({
    double? dailyBudget,
    double? monthlyBudget,
  }) {
    return AppSettings(
      dailyBudget: dailyBudget ?? this.dailyBudget,
      monthlyBudget: monthlyBudget ?? this.monthlyBudget,
    );
  }
}
