'use strict';

const express = require('express');
const solversController = require('./solvers.controller');
const optionalAuthenticate = require('../../common/middleware/optionalAuthenticate');
const { limitActor, withConcurrency } = require('../../common/middleware/rateLimiter');

const router = express.Router();

router.use(optionalAuthenticate);
router.use(limitActor('solveUser', 'solveGuest'));
const solve = (handler) => withConcurrency('solveWork', handler);

router.post('/root/bisection', solve(solversController.solveBisection));
router.post('/root/newton', solve(solversController.solveNewtonRaphson));
router.post('/root/secant', solve(solversController.solveSecant));
router.post('/root/regula-falsi', solve(solversController.solveRegulaFalsi));
router.post('/linear/gauss-elimination', solve(solversController.solveGaussElimination));
router.post('/linear/jacobi', solve(solversController.solveJacobi));
router.post('/linear/gauss-seidel', solve(solversController.solveGaussSeidel));
router.post('/interpolation/lagrange', solve(solversController.solveLagrangeInterpolation));
router.post('/interpolation/newton-divided-difference', solve(solversController.solveNewtonDividedDifference));
router.post('/interpolation/newton-forward', solve(solversController.solveNewtonForwardInterpolation));
router.post('/interpolation/newton-backward', solve(solversController.solveNewtonBackwardInterpolation));
router.post('/interpolation/central-difference', solve(solversController.solveCentralDifferenceInterpolation));
router.post('/interpolation/natural-cubic-spline', solve(solversController.solveNaturalCubicSpline));
router.post('/interpolation/quadratic', solve(solversController.solveQuadraticInterpolation));
router.post('/ode/euler', solve(solversController.solveEulerODE));
router.post('/ode/heun', solve(solversController.solveHeunODE));
router.post('/ode/rk4', solve(solversController.solveRK4ODE));
router.post('/ode/milne', solve(solversController.solveMilneODE));
router.post('/integration/trapezoidal', solve(solversController.solveTrapezoidalIntegration));
router.post('/integration/simpson-13', solve(solversController.solveSimpsonOneThirdIntegration));
router.post('/integration/simpson-38', solve(solversController.solveSimpsonThreeEighthIntegration));
router.post('/integration/gauss-legendre', solve(solversController.solveGaussLegendreIntegration));
router.post('/differentiation/forward', solve(solversController.solveForwardDifference));
router.post('/differentiation/backward', solve(solversController.solveBackwardDifference));
router.post('/differentiation/central', solve(solversController.solveCentralDifference));
router.post('/differentiation/lagrange', solve(solversController.solveLagrangeDifferentiation));
router.post('/differentiation/function-finite-difference', solve(solversController.solveFunctionFiniteDifference));

module.exports = router;
