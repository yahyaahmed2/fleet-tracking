export function makeResponse() {
    let statusCode = 200;
    let body;
    const response = {
        status(code) {
            statusCode = code;
            return this;
        },
        json(value) {
            body = value;
            return this;
        }
    };
    return {
        response,
        get statusCode() { return statusCode; },
        get body() { return body; }
    };
}
