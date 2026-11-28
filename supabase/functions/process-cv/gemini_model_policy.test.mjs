import assert from "node:assert/strict";
import test from "node:test";
import {
  expectedGeminiShape, classifyGeminiHttp, canRetryTransientStatus,
} from "./gemini_model_policy.ts";

test("accepts an explicit non-CV classification without extraction fields", () => {
  assert.equal(expectedGeminiShape("ocr", {
    document_type: "not_cv",
    classification_reason: "This appears to be an invoice.",
  }), true);
});

test("rejects a non-CV classification without an explanation", () => {
  assert.equal(expectedGeminiShape("ocr", {
    document_type: "not_cv",
    classification_reason: "",
  }), false);
});

test("requires an explicit CV classification and a complete extraction shape", () => {
  const cv = {
    document_type: "cv",
    candidate: {skills: [], experience: [], education: []},
    sections: {},
    document: {raw_text: "Professional experience and education"},
  };
  assert.equal(expectedGeminiShape("ocr", cv), true);
  assert.equal(expectedGeminiShape("ocr", {...cv, document_type: undefined}), false);
});

test("keeps transient provider errors distinct from invalid documents", () => {
  assert.equal(classifyGeminiHttp(503), "next_model");
  assert.equal(canRetryTransientStatus(503), true);
  assert.equal(classifyGeminiHttp(429), "rate_limited");
  assert.equal(canRetryTransientStatus(429), false);
});
