import SwiftUI
import CoreLocation
import MapKit
import Charts
import CoreMotion

struct Sample: Codable, Identifiable { var id = UUID(); var time: Date; var speed: Double; var lat: Double; var lon: Double }
struct Trip: Codable, Identifiable { var id = UUID(); var date: Date; var samples: [Sample]; var distance: Double }
final class Tracker: NSObject, ObservableObject, CLLocationManagerDelegate {
 @Published var speed = 0.0
 @Published var recording = false
 @Published var samples: [Sample] = []
 @Published var trips: [Trip] = []
 @Published var distance = 0.0
 @Published var status = "GPS не активовано"
 private let manager = CLLocationManager()
 private var last: CLLocation?
 override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyBest; if let data = UserDefaults.standard.data(forKey: "trips"), let saved = try? JSONDecoder().decode([Trip].self, from: data) { trips = saved } }
 func start() { manager.requestWhenInUseAuthorization(); samples = []; distance = 0; last = nil; recording = true; manager.startUpdatingLocation() }
 func stop() { recording = false; manager.stopUpdatingLocation(); speed = 0; if !samples.isEmpty { trips.insert(Trip(date: samples[0].time, samples: samples, distance: distance), at: 0); if let data = try? JSONEncoder().encode(trips) { UserDefaults.standard.set(data, forKey: "trips") } } }
 func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { status = error.localizedDescription }
 func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted { status = "Немає доступу до GPS" } }
 func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) { guard recording else { return }; for p in locations where p.horizontalAccuracy >= 0 && p.horizontalAccuracy <= 30 && abs(p.timestamp.timeIntervalSinceNow) < 15 { status = "GPS активний"; speed = max(0,p.speed) * 3.6; if let last = last { distance += p.distance(from: last) }; last = p; samples.append(Sample(time: p.timestamp, speed: speed, lat: p.coordinate.latitude, lon: p.coordinate.longitude)) } }
}
@main struct G4Manager: App { var body: some Scene { WindowGroup { Dashboard().preferredColorScheme(.dark) } } }
struct Dashboard: View {
 @StateObject private var tracker = Tracker()
 @StateObject private var bluetooth = BluetoothDiagnostics()
 var body: some View { TabView {
 NavigationStack { ScrollView { VStack(spacing: 24) {
 Text("KuKirin G4").font(.title2.bold()); Text(tracker.status).foregroundStyle(.blue)
 Text(tracker.speed.formatted(.number.precision(.fractionLength(1)))).font(.system(size: 92, weight: .bold, design: .rounded)).monospacedDigit(); Text("км/год").foregroundStyle(.secondary)
 Text("Відстань: \((tracker.distance / 1000).formatted(.number.precision(.fractionLength(2)))) км")
 Button(tracker.recording ? "Завершити запис" : "Почати запис") { if tracker.recording { tracker.stop() } else { tracker.start() } }.buttonStyle(.borderedProminent)
 Text("Керуйте застосунком лише після зупинки.").font(.caption).foregroundStyle(.secondary)
 TripView(samples: tracker.samples)
 }.padding() }.navigationTitle("G4 Manager") }.tabItem { Label("Головна", systemImage: "house") }
 NavigationStack { List(tracker.trips) { trip in NavigationLink { ScrollView { TripView(samples: trip.samples).padding() } } label: { VStack(alignment: .leading) { Text(trip.date.formatted()); Text("\((trip.distance / 1000).formatted()) км").foregroundStyle(.secondary) } } }.navigationTitle("Поїздки") }.tabItem { Label("Статистика", systemImage: "chart.bar") }
 NavigationStack { Form { BluetoothPanel(bluetooth: bluetooth); Section("Телеметрія G4") { Text("Напруга, струм та помилки: протокол не підтверджено") }; Section("Безпека") { Text("Не використовуйте телефон під час руху. Датчик нахилу потребує перевірки кріплення та калібрування; у цій версії не реалізований.") }; Section("Дані") { Text("Маршрути зберігаються локально. Запис працює лише на передньому плані.") } }.navigationTitle("Налаштування") }.tabItem { Label("Налаштування", systemImage: "gearshape") }
 }.tint(.blue) }
}
struct TripView: View { let samples: [Sample]; var body: some View { VStack(alignment: .leading, spacing: 16) { if samples.count > 1 { Text("Маршрут").font(.headline); Map { MapPolyline(coordinates: samples.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }).stroke(.blue, lineWidth: 4) }.frame(height: 240).clipShape(RoundedRectangle(cornerRadius: 16)); Text("Швидкість, км/год").font(.headline); Chart(samples) { s in LineMark(x: .value("Час", s.time), y: .value("Швидкість", s.speed)) }.frame(height: 180) } else { Text("Маршрут ще не записано").foregroundStyle(.secondary) } } } }
