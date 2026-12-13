import XCTest
import CoreLocation
@testable import Spotr

/// Swipe mezi spoty na otevrene karte (od verze 1.2).
final class SpotSwipeTests: XCTestCase {

    private func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))! }
    private func at(_ lat: Double, _ lon: Double) -> CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }

    func testOrderByDistanceFromOrigin() {
        let origin = (id: id(0), coordinate: at(50.1000, 14.4000))
        let candidates = [
            (id: id(3), coordinate: at(50.1030, 14.4000)),   // asi 330 m
            (id: id(1), coordinate: at(50.1005, 14.4000)),   // asi 55 m
            (id: id(2), coordinate: at(50.1000, 14.4030)),   // asi 215 m
            (id: id(0), coordinate: at(50.1000, 14.4000)),   // puvodni spot znovu: jen jednou
        ]
        XCTAssertEqual(SpotSwipeOrder.make(origin: origin, candidates: candidates), [id(0), id(1), id(2), id(3)])
    }

    func testOrderNotChained() {
        // Retezem by po A (100 m na sever) prisel B (dalsich 100 m na sever), od puvodniho je ale blizsi C (150 m na jih).
        let origin = (id: id(0), coordinate: at(50.0, 14.0))
        let a = (id: id(1), coordinate: at(50.0009, 14.0))
        let b = (id: id(2), coordinate: at(50.0018, 14.0))
        let c = (id: id(3), coordinate: at(49.99865, 14.0))
        XCTAssertEqual(SpotSwipeOrder.make(origin: origin, candidates: [b, c, a]), [id(0), id(1), id(3), id(2)])
    }

    func testOrderLimitAndTies() {
        let origin = (id: id(0), coordinate: at(50.0, 14.0))
        let many = (1...80).map { (id: id($0), coordinate: at(50.0 + Double($0) * 0.0001, 14.0)) }
        let order = SpotSwipeOrder.make(origin: origin, candidates: many.reversed())
        XCTAssertEqual(order.count, SpotSwipeOrder.limit)
        XCTAssertEqual(order.prefix(3), [id(0), id(1), id(2)])
        // Stejna vzdalenost: pokazde stejne poradi.
        let tie = [(id: id(9), coordinate: at(50.001, 14.0)), (id: id(8), coordinate: at(50.001, 14.0))]
        XCTAssertEqual(SpotSwipeOrder.make(origin: origin, candidates: tie), [id(0), id(8), id(9)])
        XCTAssertEqual(SpotSwipeOrder.make(origin: origin, candidates: [], limit: 50), [id(0)])
    }

    func testIndexStep() {
        XCTAssertEqual(SpotSwipeOrder.index(from: 0, step: 1, count: 3), 1)
        XCTAssertEqual(SpotSwipeOrder.index(from: 2, step: -1, count: 3), 1)
        XCTAssertNil(SpotSwipeOrder.index(from: 0, step: -1, count: 3))
        XCTAssertNil(SpotSwipeOrder.index(from: 2, step: 1, count: 3))
        XCTAssertNil(SpotSwipeOrder.index(from: 0, step: 1, count: 1))
    }

    func testAxis() {
        XCTAssertNil(SwipeAxis.decide(dx: 4, dy: 3))
        XCTAssertEqual(SwipeAxis.decide(dx: -40, dy: 8), .horizontal)
        XCTAssertEqual(SwipeAxis.decide(dx: 12, dy: 40), .vertical)
        // Sikmo: scroll karty, ne dalsi spot.
        XCTAssertEqual(SwipeAxis.decide(dx: 30, dy: 28), .vertical)
    }

    func testOwner() {
        // Rozhodnuti Krystofa: po fotce dalsi fotka, jinde dalsi spot, jedna fotka = spot.
        XCTAssertEqual(SwipeOwner.of(startedOnPhoto: true, photoCount: 3), .photos)
        XCTAssertEqual(SwipeOwner.of(startedOnPhoto: true, photoCount: 1), .spots)
        XCTAssertEqual(SwipeOwner.of(startedOnPhoto: true, photoCount: 0), .spots)
        XCTAssertEqual(SwipeOwner.of(startedOnPhoto: false, photoCount: 3), .spots)
    }

    func testStepDecision() {
        // Pres ctvrtinu sirky doleva = dalsi spot.
        XCTAssertEqual(SwipeStep.decide(translation: -120, predicted: -130, width: 400, hasNext: true, hasPrevious: false), .next)
        // Malo: zpet na misto.
        XCTAssertNil(SwipeStep.decide(translation: -60, predicted: -80, width: 400, hasNext: true, hasPrevious: true))
        // Rychle svihnuti staci i na kratky tah.
        XCTAssertEqual(SwipeStep.decide(translation: 40, predicted: 300, width: 400, hasNext: true, hasPrevious: true), .previous)
        // Dlouhy tah a svihnuti zpet: nic.
        XCTAssertNil(SwipeStep.decide(translation: -150, predicted: 260, width: 400, hasNext: true, hasPrevious: true))
        // Neni kam: nic.
        XCTAssertNil(SwipeStep.decide(translation: 200, predicted: 300, width: 400, hasNext: true, hasPrevious: false))
        XCTAssertNil(SwipeStep.decide(translation: -200, predicted: -300, width: 400, hasNext: false, hasPrevious: true))
        XCTAssertNil(SwipeStep.decide(translation: -200, predicted: -300, width: 0, hasNext: true, hasPrevious: true))
    }

    func testFollow() {
        XCTAssertEqual(SwipeStep.follow(translation: -100, hasNext: true, hasPrevious: false), -100)
        // Na prvnim spotu doprava jen ztuha.
        XCTAssertEqual(SwipeStep.follow(translation: 100, hasNext: true, hasPrevious: false), 25)
    }

    func testHint() {
        XCTAssertTrue(SwipeHintRule.shouldShow(alreadyShown: false, hasNext: true))
        XCTAssertFalse(SwipeHintRule.shouldShow(alreadyShown: true, hasNext: true))
        // Bez spotu v okoli neni co ukazovat.
        XCTAssertFalse(SwipeHintRule.shouldShow(alreadyShown: false, hasNext: false))
    }
}
