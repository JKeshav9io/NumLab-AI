'use strict';

const { Router } = require('express');
const reportsController = require('./reports.controller');
const authenticate = require('../../common/middleware/authenticate');
const { createReportLimiter, withConcurrency } = require('../../common/middleware/rateLimiter');

module.exports = function createReportsRoutes(reportLimiter = createReportLimiter()) {
  const router = Router();
  router.post('/:runId', authenticate, reportLimiter,
    withConcurrency('reportWork', reportsController.generateReport, 'reportPerUser'));
  return router;
};
