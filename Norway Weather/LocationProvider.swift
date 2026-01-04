import Foundation
import CoreLocation
import Combine

final class LocationProvider: NSObject, ObservableObject {
    @Published var status: CLAuthorizationStatus?
    @Published var lastKnownLocation: CLLocation?
    @Published var errorMessage: String?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func request() {
        // Reflect current status immediately so UI shows something.
        status = manager.authorizationStatus

        // Ask for permission (will prompt if not determined).
        manager.requestWhenInUseAuthorization()

        // If already authorized on macOS, start updates now; otherwise wait for delegate.
        if manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }
}

extension LocationProvider: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        status = newStatus

        switch newStatus {
        case .authorizedAlways:
            manager.startUpdatingLocation()
        case .denied, .restricted:
            errorMessage = "Location access denied. Update permissions in System Settings > Privacy & Security > Location Services."
        case .notDetermined:
            // Waiting for user decision
            break
        @unknown default:
            errorMessage = "Unknown authorization status."
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        lastKnownLocation = location
        // Optional: stop if you only need one fix
        // manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        errorMessage = error.localizedDescription
    }
}
