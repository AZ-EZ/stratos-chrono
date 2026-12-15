import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Main entry point for Stratos Chrono watch face (AZwatchfaces).
class StratosApp extends Application.AppBase {
    private var _view as StratosView?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new StratosView();
        _view = view;
        return [view, new StratosDelegate(view)];
    }

    function onSettingsChanged() as Void {
        if (_view != null) {
            (_view as StratosView).reloadSettings();
        }
        WatchUi.requestUpdate();
    }
}

//! Handles Connect IQ 1Hz partial-update power-budget exhaustion gracefully.
class StratosDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as StratosView;

    function initialize(view as StratosView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPowerBudgetExceeded(powerInfo as WatchUi.WatchFacePowerInfo) as Void {
        _view.disablePartialUpdates();
    }
}
