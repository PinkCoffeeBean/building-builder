import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ZonnewijzerApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new ZonnewijzerView()];
    }

    // Wordt aangeroepen als je instellingen wijzigt in de Connect IQ-app
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }
}
