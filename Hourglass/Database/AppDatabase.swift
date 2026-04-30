import Dependencies
import Foundation
import SQLiteData

extension DependencyValues {
    mutating func bootstrapDatabase() throws {
        let database = try SQLiteData.defaultDatabase()
        var migrator = DatabaseMigrator()
        #if DEBUG
        migrator.eraseDatabaseOnSchemaChange = true
        #endif

        migrator.registerMigration("Create hourglasses") { db in
            try #sql(
                """
                CREATE TABLE "hourglasses" (
                    "id" TEXT PRIMARY KEY NOT NULL,
                    "durationMinutes" INTEGER NOT NULL,
                    "createdAt" TEXT NOT NULL
                ) STRICT
                """
            )
            .execute(db)
        }

        try migrator.migrate(database)
        defaultDatabase = database
    }
}
