/// Lets a bottom-tab page take the Android back button before the
/// Shell does.
///
/// The Shell keeps its tabs in an IndexedStack, so every tab stays
/// mounted. A PopScope inside an offstage tab would still block back
/// for the whole route; instead each tab that shows an in-place
/// sub-view (Quran's Juz list, Hadith search results) attaches a
/// handler here, and the Shell asks only the visible tab.
class TabBackController {
  /// Returns true when the tab consumed back (it closed a sub-view).
  bool Function()? handler;

  /// Asks the tab to go back one step inside itself.
  bool handleBack() => handler?.call() ?? false;
}
