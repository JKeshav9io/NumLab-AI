'use strict';

const { pipeline } = require('node:stream/promises');
const { AppError, errorCodes } = require('../../common/errors');
const { abortOnDisconnect } = require('../../common/utils/cancellation');
const logger = require('../../config/logger');
const solverRunRepository = require('../../db/repositories/solverRunRepository');
const reportService = require('./report.service');
const { validateReportParam } = require('./reports.validator');

const REPORT_DELIVERY_TIMEOUT_MS = 30_000;

async function generateReport(req, res) {
  const { runId } = validateReportParam(req.params);
  const { signal, dispose } = abortOnDisconnect(res);
  try {
    const run = await solverRunRepository.findOwnedReportRun(runId, req.user.id);
    if (signal.aborted) return;
    if (!run) throw new AppError('Solver run not found', 404, errorCodes.NOT_FOUND);

    const pdf = reportService.createSolverReportStream(run);
    const method = String(run.method || 'solver-run').slice(0, 60).replace(/[^a-zA-Z0-9_-]/g, '-').toLowerCase();
    const date = new Date().toISOString().slice(0, 10);
    const filename = `numlab-report-${method}-${run.id.slice(0, 8)}-${date}.pdf`;
    res.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="${filename}"`,
    });

    const timeout = AbortSignal.timeout(REPORT_DELIVERY_TIMEOUT_MS);
    try {
      // Await delivery so a slow client retains its report concurrency slot.
      await pipeline(pdf, reportService.limitReportBytes(), res, {
        signal: AbortSignal.any([signal, timeout]),
      });
    } catch (error) {
      if (!signal.aborted || timeout.aborted || error.code !== 'ABORT_ERR') {
        logger.warn({ code: error.code, requestId: req.id }, 'PDF delivery interrupted');
      }
      // Pipeline destroys damaged or cancelled streams. Never append JSON to a PDF.
    }
  } finally {
    dispose();
  }
}

module.exports = { generateReport };
