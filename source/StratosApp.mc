import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

//! Main entry point for Stratos Chrono watch face (AZwatchfaces).
//! Also the background entry: the Open-Meteo backup weather service (OnlineWx) runs every five minutes.
(:background)
class StratosApp extends Application.AppBase {
    private var _view = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() {
        var view = new StratosView();
        _view = view;
        schedule();
        return [view, new StratosDelegate(view)];
    }

    //! Open-Meteo backup: the background service wakes every five minutes (see OnlineWx).
    function schedule() as Void {
        try {
            if (OnlineWx.enabled()) {
                Background.registerForTemporalEvent(new Time.Duration(300));
            } else {
                Background.deleteTemporalEvent();
                Application.Storage.deleteValue("wxOnline");
                Application.Storage.deleteValue("wxLoc");
                Application.Storage.deleteValue("wxStatus");
            }
        } catch (e) {
        }
    }

    function getServiceDelegate() {
        return [new OnlineWxService()];
    }

    function onBackgroundData(data) as Void {
        if (_view != null) {
            _view.forceRefresh();
        }
        WatchUi.requestUpdate();
    }

    function onSettingsChanged() as Void {
        // The last background status may be about the old settings (say, a location that has just been typed in).
        try { Application.Storage.deleteValue("wxStatus"); } catch (e) { }
        schedule();
        if (_view != null) {
            _view.reloadSettings();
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
