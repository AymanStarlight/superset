//
//  ExerciseSearchTests.swift
//  SupersetTests
//

import Foundation
import Testing
@testable import Superset

@MainActor
struct ExerciseSearchTests {
    private func found(_ text: String) throws -> [String] {
        let query = try #require(SearchQuery(text))
        return ExerciseLibrary.all.map(\.name).filter(query.matches)
    }

    @Test func wordsCanBeInAnyOrderAndUnfinished() throws {
        #expect(try found("press ben").contains("Bench press"))
        #expect(try !found("press ben").contains("Overhead press"))
    }

    @Test(arguments: ["push-up", "push up", "pushup", "PUSH ups", " Push-Ups "])
    func spellingDoesntMatter(_ text: String) throws {
        #expect(try found(text).contains("Push-up"))
    }

    @Test func pluralsFindTheName() throws {
        #expect(try found("squats") == found("squat"))
        #expect(try found("bench presses").contains("Bench press"))
        #expect(try found("farmers").contains("Farmer's carry"))
        #expect(try found("farmer's").contains("Farmer's carry"))
    }

    @Test func aWordIsFoundFromItsStart() throws {
        #expect(try !found("arm").contains("Farmer's carry"))
    }

    @Test func onlyRealTextIsASearch() {
        #expect(SearchQuery("") == nil)
        #expect(SearchQuery(" - ") == nil)
    }

    @Test func foundWordsAreMarked() throws {
        let marked = try #require(SearchQuery("squats")).marked("Bulgarian split squat")
        #expect(marked.map(\.word) == ["Bulgarian", "split", "squat"])
        #expect(marked.map(\.isMatch) == [false, false, true])
    }

    @Test func theSummaryCounts() throws {
        let query = try #require(SearchQuery("Squat "))
        #expect(ExerciseChooser.summary(of: query, count: 12) == "12 exercises matching on \"squat\"")
        #expect(ExerciseChooser.summary(of: query, count: 1) == "1 exercise matching on \"squat\"")
        #expect(ExerciseChooser.summary(of: query, count: 0) == "No exercises matching on \"squat\"")
    }

    @Test func theLastFewSearchesAreKept() throws {
        let suite = "ExerciseSearchTests-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let search = ExerciseSearch(defaults: defaults)
        for text in ["Squat", "Curl", "", "Row", "squat", "Plank", "Press"] {
            search.open()
            search.text = text
            search.close()
        }
        #expect(search.recent == ["Press", "Plank", "squat", "Row"])
        #expect(ExerciseSearch(defaults: defaults).recent == search.recent)

        // Clearing isn't searching.
        search.open()
        search.text = "Dips"
        search.clear()
        #expect(search.recent.first == "Press")
    }
}
