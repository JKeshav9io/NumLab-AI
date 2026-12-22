'use strict';

const PDFDocument = require('pdfkit');
const { Transform } = require('node:stream');
const logger = require('../../config/logger');
const { AppError, errorCodes } = require('../../common/errors');
const { renderBasicTemplate } = require('./templates/basic.template');

const MAX_REPORT_PAGES = 24;
const MAX_REPORT_BYTES = 2 * 1024 * 1024;

function reportError(message = 'Failed to generate PDF report', status = 500) {
  return new AppError(message, status, errorCodes.REPORT_GENERATION_ERROR);
}

function isRecord(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function validateReportRun(run) {
  if (run.oversized) throw reportError('This stored calculation exceeds the report size limit', 422);
  if (!isRecord(run.inputPayload) || !isRecord(run.outputPayload)
    || !isRecord(run.outputPayload.finalAnswer)) {
    throw reportError('This stored calculation does not contain a valid report result', 422);
  }
}

function createSolverReportStream(run) {
  validateReportRun(run);
  let doc;
  try {
    doc = new PDFDocument({
      size: 'A4',
      margins: { top: 40, bottom: 40, left: 40, right: 40 },
      bufferPages: true,
      info: {
        Title: `NumLab AI Report - ${String(run.method || 'Solver Run').slice(0, 100)}`,
        Author: 'NumLab AI',
        Subject: 'Numerical Method Lab Report',
        CreationDate: new Date(),
      },
    });
    let pages = 1;
    doc.on('pageAdded', () => {
      if (++pages > MAX_REPORT_PAGES) throw reportError('The report exceeds the page limit', 422);
    });
    renderBasicTemplate(doc, run);
    doc.end();
    if (doc.readableLength > MAX_REPORT_BYTES) throw reportError('The report exceeds the PDF size limit', 422);
    return doc;
  } catch (error) {
    doc?.destroy();
    if (error instanceof AppError) throw error;
    logger.error({ code: error.code }, 'PDF rendering failed');
    throw reportError();
  }
}

function limitReportBytes() {
  let bytes = 0;
  return new Transform({
    transform(chunk, _encoding, callback) {
      bytes += chunk.length;
      if (bytes > MAX_REPORT_BYTES) callback(reportError());
      else callback(null, chunk);
    },
  });
}

module.exports = { createSolverReportStream, limitReportBytes };
