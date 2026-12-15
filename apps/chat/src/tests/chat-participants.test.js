import assert from "node:assert/strict";
import mongoose from "mongoose";
import test from "node:test";
import { searchChatParticipants } from "../services/chat.service.js";

test("searches participants by escaped email prefix and excludes the requester", async () => {
    const originalCollection = mongoose.connection.collection;
    const currentUserId = new mongoose.Types.ObjectId(
        "507f1f77bcf86cd799439011"
    );
    const participantId = new mongoose.Types.ObjectId(
        "507f1f77bcf86cd799439012"
    );
    mongoose.connection.collection = (name) => {
        assert.equal(name, "users");
        return {
            find(filter, options) {
                assert.deepEqual(filter, {
                    _id: { $ne: currentUserId },
                    email: { $regex: "^alex\\+" }
                });
                assert.deepEqual(options, {
                    projection: { _id: 1, email: 1 }
                });
                return {
                    sort(sortOrder) {
                        assert.deepEqual(sortOrder, { email: 1 });
                        return this;
                    },
                    limit(limit) {
                        assert.equal(limit, 20);
                        return this;
                    },
                    toArray: async () => [{
                        _id: participantId,
                        email: "alex+fleet@example.com"
                    }]
                };
            }
        };
    };

    try {
        const participants = await searchChatParticipants(
            "alex+",
            currentUserId.toString()
        );
        assert.deepEqual(participants, [{
            id: participantId.toString(),
            email: "alex+fleet@example.com"
        }]);
    } finally {
        mongoose.connection.collection = originalCollection;
    }
});

test("rejects short participant searches before querying users", async () => {
    const originalCollection = mongoose.connection.collection;
    mongoose.connection.collection = () => {
        throw new Error("User lookup should not run.");
    };

    try {
        await assert.rejects(
            searchChatParticipants("a", "507f1f77bcf86cd799439011"),
            { message: "Search must be between 2 and 80 characters.", status: 400 }
        );
    } finally {
        mongoose.connection.collection = originalCollection;
    }
});
