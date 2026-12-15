import assert from "node:assert/strict";
import test from "node:test";
import { ChatModel } from "../models/chat.model.js";
import { MessageModel } from "../models/message.model.js";
import { getMessageHistoryHandler } from "../controllers/message.controller.js";
import { getChatMessages } from "../services/message.service.js";

test("returns the newest page in chronological order and indicates older messages", async () => {
    const originals = {
        chatExists: ChatModel.exists,
        messageFind: MessageModel.find
    };
    const messages = [{ _id: "newer" }, { _id: "older" }, { _id: "oldest" }];
    const query = {
        sortOrder: undefined,
        offset: undefined,
        limitCount: undefined,
        sort(value) {
            this.sortOrder = value;
            return this;
        },
        skip(value) {
            this.offset = value;
            return this;
        },
        limit(value) {
            this.limitCount = value;
            return this;
        },
        async lean() {
            return messages;
        }
    };

    ChatModel.exists = async (filter) => {
        assert.deepEqual(filter, {
            _id: "507f1f77bcf86cd799439011",
            users: "user-1"
        });
        return { _id: "507f1f77bcf86cd799439011" };
    };
    MessageModel.find = (filter) => {
        assert.deepEqual(filter, { chat: "507f1f77bcf86cd799439011" });
        return query;
    };

    try {
        const result = await getChatMessages(
            "507f1f77bcf86cd799439011",
            "user-1",
            20,
            2
        );
        assert.deepEqual(query.sortOrder, { createdAt: -1, _id: -1 });
        assert.equal(query.offset, 20);
        assert.equal(query.limitCount, 3);
        assert.deepEqual(result, {
            messages: [{ _id: "older" }, { _id: "newer" }],
            hasMore: true
        });
    } finally {
        ChatModel.exists = originals.chatExists;
        MessageModel.find = originals.messageFind;
    }
});

test("history endpoint returns paginated messages for the authenticated chat member", async () => {
    const originals = {
        chatExists: ChatModel.exists,
        messageFind: MessageModel.find
    };
    const messages = [{ _id: "newer" }, { _id: "older" }, { _id: "oldest" }];
    const query = {
        sort() {
            return this;
        },
        skip(value) {
            assert.equal(value, 2);
            return this;
        },
        limit(value) {
            assert.equal(value, 3);
            return this;
        },
        async lean() {
            return messages;
        }
    };
    const result = { statusCode: undefined, body: undefined };
    const response = {
        status(statusCode) {
            result.statusCode = statusCode;
            return this;
        },
        json(body) {
            result.body = body;
            return this;
        }
    };

    ChatModel.exists = async () => ({ _id: "507f1f77bcf86cd799439011" });
    MessageModel.find = () => query;

    try {
        await getMessageHistoryHandler({
            params: { chatId: "507f1f77bcf86cd799439011" },
            query: { page: "2", limit: "2" },
            user: { id: "user-1" }
        }, response);
        assert.equal(result.statusCode, 200);
        assert.deepEqual(result.body, {
            data: [{ _id: "older" }, { _id: "newer" }],
            pagination: { page: 2, limit: 2, hasMore: true }
        });
    } finally {
        ChatModel.exists = originals.chatExists;
        MessageModel.find = originals.messageFind;
    }
});

test("history endpoint rejects invalid pagination before querying chat membership", async () => {
    const originalExists = ChatModel.exists;
    let checkedMembership = false;
    ChatModel.exists = async () => {
        checkedMembership = true;
        return null;
    };
    const result = { statusCode: undefined, body: undefined };
    const response = {
        status(statusCode) {
            result.statusCode = statusCode;
            return this;
        },
        json(body) {
            result.body = body;
            return this;
        }
    };

    try {
        await getMessageHistoryHandler({
            params: { chatId: "507f1f77bcf86cd799439011" },
            query: { page: "0" },
            user: { id: "user-1" }
        }, response);
        assert.equal(result.statusCode, 400);
        assert.deepEqual(result.body, { error: "Invalid pagination." });
        assert.equal(checkedMembership, false);
    } finally {
        ChatModel.exists = originalExists;
    }
});

test("does not query messages when the user is not a chat member", async () => {
    const originalExists = ChatModel.exists;
    const originalFind = MessageModel.find;
    let queriedMessages = false;
    ChatModel.exists = async () => null;
    MessageModel.find = () => {
        queriedMessages = true;
        throw new Error("Messages must not be queried.");
    };

    try {
        await assert.rejects(
            getChatMessages("507f1f77bcf86cd799439011", "user-1", 0, 50),
            { message: "Chat not found.", status: 404 }
        );
        assert.equal(queriedMessages, false);
    } finally {
        ChatModel.exists = originalExists;
        MessageModel.find = originalFind;
    }
});
