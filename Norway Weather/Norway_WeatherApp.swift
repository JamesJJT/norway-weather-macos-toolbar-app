//
//  Norway_WeatherApp.swift
//  Norway Weather
//
//  Created by James Stevens on 04/01/2026.
//

import SwiftUI
import CoreLocation

@main
struct Norway_WeatherApp: App {
    @StateObject private var locationProvider = LocationProvider()
    @State private var rawResponse: String? = nil
    @State private var airTemp: Double? = nil
    @State private var forcast: Forecast? = nil

    private func fetchWeather(lat: Double, lon: Double) async {
        var components = URLComponents(string: "https://api.met.no/weatherapi/locationforecast/2.0/compact")!
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lon", value: String(lon))
        ]
        guard let url = components.url else { return }

        // Log the URL being requested to aid diagnostics
        print("Requesting:", url.absoluteString)

        var request = URLRequest(url: url)
        // MET Norway requires a descriptive User-Agent per their policy
        request.setValue("NorwayWeatherApp/1.0 (support@example.com)", forHTTPHeaderField: "User-Agent")
        // Explicitly state we accept JSON back
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                self.rawResponse = "HTTP \(http.statusCode)\n" + (String(data: data, encoding: .utf8) ?? "<non-UTF8 response>")
                print("HTTP error:", http.statusCode)
                return
            }
            let decoded = try JSONDecoder().decode(Forecast.self, from: data)
            
            self.airTemp = decoded.properties.timeseries.first?.data.instant.details.air_temperature
            self.forcast = decoded
            self.rawResponse = String(data: data, encoding: .utf8) ?? "<non-UTF8 response>"
        } catch {
            let nsError = error as NSError
            // Surface detailed diagnostics including domain/code for cases like -1003 (cannot find host)
            let message = "Request failed: \(nsError.localizedDescription) (\(nsError.domain) \(nsError.code))\n\(nsError.userInfo)"
            self.rawResponse = message
            print("Networking error:", nsError.domain, nsError.code, nsError.userInfo)
        }
    }

    var body: some Scene {
        MenuBarExtra("My App", systemImage: "location.circle.fill") {
            VStack(alignment: .leading, spacing: 8) {
                Group {
                    if let error = locationProvider.errorMessage {
                        Text("Error: \(error)")
                            .foregroundStyle(.red)
                    } else if let loc = locationProvider.lastKnownLocation {
                        Text("Latitude: \(loc.coordinate.latitude, specifier: "%.2f")")
                        Text("Longitude: \(loc.coordinate.longitude, specifier: "%.2f")")
                    } else {
                        Text("Location: —")
                    }
                }
                
                if let airTemp = airTemp {
                    Divider()
                    Text("Air temperature: \(airTemp, specifier: "%.1f")°C")
                }

                Divider()

                Button("Update Weather/Location") {
                    locationProvider.request()
                    if let loc = locationProvider.lastKnownLocation {
                        Task { await fetchWeather(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude) }
                    }
                }
            }
            .task {
                locationProvider.request()
            }
            .onChange(of: locationProvider.lastKnownLocation) { _, newValue in
                guard let loc = newValue else { return }
                Task { await fetchWeather(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude) }
            }
            .padding()
            .frame(minWidth: 500)
        }
    }
}

struct Forecast: Codable {
    let properties: Properties
}

struct Properties: Codable {
    let timeseries: [TimeSeries]
}

struct TimeSeries: Codable {
    let data: DataBlock
}

struct DataBlock: Codable {
    let instant: Instant
}

struct Instant: Codable {
    let details: Details
}

struct Details: Codable {
    let air_temperature: Double
}
