'use strict';

/**
 * Renders the basic NumLab AI lab report layout into a PDFKit document.
 * @param {PDFDocument} doc - PDFKit document instance
 * @param {Object} run - SolverRun database record with inputPayload, outputPayload, and aiExplanations
 */
function renderBasicTemplate(doc, run) {
  const primaryColor = '#1e3a8a'; // Dark blue
  const secondaryColor = '#3b82f6'; // Light blue
  const textColor = '#1f2937'; // Dark gray
  const lightGray = '#f3f4f6';
  const borderGray = '#d1d5db';
  const accentGreen = '#16a34a';
  const accentRed = '#dc2626';

  const output = run.outputPayload || {};
  const input = run.inputPayload || {};
  const latestExplanation = run.latestExplanation;

  const pageWidth = doc.page.width - doc.page.margins.left - doc.page.margins.right;

  // ----------------------------------------------------
  // 1. Header Banner & Branding
  // ----------------------------------------------------
  // Vector drawing does not advance PDFKit's text cursor. Measure the banner
  // from its own origin, then resume normal body flow below its full height.
  const headerTop = doc.y;
  const headerPadding = 10;
  const headerLeft = doc.page.margins.left + 15;
  const headerTextWidth = pageWidth - 30;
  doc.font('Helvetica-Bold').fontSize(18);
  const headingHeight = doc.currentLineHeight(true);
  const metadata = `Generated: ${new Date(run.createdAt || Date.now()).toUTCString()}  |  ID: ${run.id || 'N/A'}`;
  doc.font('Helvetica').fontSize(9);
  const metadataHeight = doc.heightOfString(metadata, { width: headerTextWidth });
  const metadataTop = headerTop + headerPadding + headingHeight + 4;
  const headerHeight = Math.max(55, metadataTop - headerTop + metadataHeight + headerPadding);

  doc.rect(doc.page.margins.left, headerTop, pageWidth, headerHeight).fill(primaryColor);

  doc
    .fillColor('#ffffff')
    .font('Helvetica-Bold')
    .fontSize(18)
    .text('NumLab AI', headerLeft, headerTop + headerPadding, { width: headerTextWidth, continued: true })
    .font('Helvetica')
    .fontSize(11)
    .fillColor('#93c5fd')
    .text('   Numerical Computation Lab Report');

  doc
    .fontSize(9)
    .fillColor('#bfdbfe')
    .text(metadata, headerLeft, metadataTop, { width: headerTextWidth });

  doc.x = doc.page.margins.left;
  doc.y = headerTop + headerHeight;
  doc.moveDown();

  // ----------------------------------------------------
  // 2. Executive Summary / Run Overview
  // ----------------------------------------------------
  const statusColor = output.status === 'converged' ? accentGreen : accentRed;

  doc
    .font('Helvetica-Bold')
    .fontSize(14)
    .fillColor(primaryColor)
    .text(displayValue(output.method || run.method || 'Numerical Method Solution', 400));

  doc.moveDown(0.3);

  // Status & Timing summary badges
  const startY = doc.y;
  doc
    .rect(doc.page.margins.left, startY, pageWidth, 28)
    .fillAndStroke(lightGray, borderGray);

  doc
    .font('Helvetica-Bold')
    .fontSize(9)
    .fillColor(textColor)
    .text('Status: ', doc.page.margins.left + 10, startY + 9, { continued: true })
    .fillColor(statusColor)
    .text(displayValue(output.status || 'completed', 40).toUpperCase(), { continued: true })
    .fillColor(textColor)
    .text('   |   Execution Time: ', { continued: true })
    .font('Helvetica')
    .text(`${output.executionTimeMs ?? 0} ms`, { continued: true })
    .font('Helvetica-Bold')
    .text('   |   Iterations: ', { continued: true })
    .font('Helvetica')
    .text(`${output.finalAnswer.iterationsUsed ?? output.finalAnswer.stepsUsed ?? output.iterations?.length ?? 0}`);

  doc.moveDown(2);

  // ----------------------------------------------------
  // 3. Problem Parameters & Inputs
  // ----------------------------------------------------
  renderSectionHeading(doc, '1. Problem Input & Parameters', primaryColor);

  doc.font('Helvetica').fontSize(9).fillColor(textColor);
  const inputEntries = Object.entries(input)
    .filter(([k]) => !['includeExplanation', 'includeGraphData'].includes(k)).slice(0, 24);

  if (inputEntries.length > 0) {
    inputEntries.forEach(([key, val]) => {
      const formattedVal = displayValue(val, 90);
      doc
        .font('Helvetica-Bold')
        .text(`• ${formatKeyName(key)}: `, { continued: true })
        .font('Courier')
        .text(formattedVal);
    });
  } else {
    doc.text('No input parameters recorded.');
  }

  doc.moveDown(1.5);

  // ----------------------------------------------------
  // 4. Final Answer & Results
  // ----------------------------------------------------
  renderSectionHeading(doc, '2. Final Solution & Results', primaryColor);

  const finalAnswerEntries = Object.entries(output.finalAnswer).slice(0, 24);
  if (finalAnswerEntries.length) {
    for (const [key, value] of finalAnswerEntries) {
      const display = displayValue(value, 1000);
      const label = formatKeyName(key);
      doc.font('Courier-Bold').fontSize(9);
      const textWidth = pageWidth - 20;
      const rowHeight = doc.heightOfString(label + ': ' + display, { width: textWidth }) + 8;
      checkPageSpace(doc, rowHeight);
      const rowY = doc.y;
      doc.rect(doc.page.margins.left, rowY, pageWidth, rowHeight).fillAndStroke('#eff6ff', '#bfdbfe');
      doc.font('Helvetica-Bold').fillColor(primaryColor)
        .text(label + ': ', doc.page.margins.left + 10, rowY + 4, { width: textWidth, continued: true })
        .font('Courier-Bold').fillColor(textColor).text(display);
      doc.x = doc.page.margins.left;
      doc.y = rowY + rowHeight;
    }
  } else {
    doc.font('Helvetica').fontSize(9).fillColor(textColor).text('No structured final answer recorded.');
  }

  doc.moveDown(1.5);

  // ----------------------------------------------------
  // 5. Warnings (if any)
  // ----------------------------------------------------
  if (Array.isArray(output.warnings) && output.warnings.length > 0) {
    renderSectionHeading(doc, 'Warnings & Convergence Notices', '#b45309');
    output.warnings.slice(0, 20).forEach((warn) => {
      doc
        .font('Helvetica')
        .fontSize(9)
        .fillColor('#92400e')
        .text(`⚠️  ${displayValue(warn, 250)}`);
    });
    doc.moveDown(1.5);
  }

  // ----------------------------------------------------
  // 6. Step-by-Step Iteration Table
  // ----------------------------------------------------
  if (Array.isArray(output.iterations) && output.iterations.length > 0) {
    checkPageSpace(doc, 140);
    renderSectionHeading(doc, '3. Step-by-Step Iterations', primaryColor);

    renderIterationTable(doc, output.iterations, pageWidth);
    doc.moveDown(1.5);
  }

  // ----------------------------------------------------
  // 7. Vector Visualization / Graph (if graphData exists)
  // ----------------------------------------------------
  if (output.graphData) {
    checkPageSpace(doc, 180);
    renderSectionHeading(doc, '4. Graphical Visualization', primaryColor);
    renderVectorChart(doc, output.graphData, pageWidth);
    doc.moveDown(1.5);
  }

  // ----------------------------------------------------
  // 8. AI Pedagogical Explanation (if present)
  // ----------------------------------------------------
  if (latestExplanation && latestExplanation.responseText) {
    checkPageSpace(doc, 140);
    renderSectionHeading(doc, '5. AI Pedagogical Analysis', primaryColor);

    const explanationText = displayValue(latestExplanation.responseText, 8000).trim()
      + (latestExplanation.excerpt ? '\n[Explanation excerpt]' : '');
    const focusMode = displayValue(latestExplanation.focusMode || 'steps', 32);

    doc
      .font('Helvetica-Bold')
      .fontSize(9)
      .fillColor(secondaryColor)
      .text(`Focus Mode: ${focusMode.toUpperCase()}`);

    doc.moveDown(0.5);

    // Callout box for AI text
    const textStartY = doc.y;
    doc
      .rect(doc.page.margins.left, textStartY, 4, 30) // Left accent stripe
      .fill(secondaryColor);

    doc
      .font('Helvetica')
      .fontSize(9)
      .fillColor(textColor)
      .text(explanationText, doc.page.margins.left + 12, textStartY, {
        width: pageWidth - 16,
        align: 'left',
        lineGap: 2,
      });

    doc.moveDown(1.5);
  }

  // ----------------------------------------------------
  // 9. Page Numbers in Footer
  // ----------------------------------------------------
  const range = doc.bufferedPageRange();
  const bodyX = doc.x;
  const bodyY = doc.y;
  for (let i = range.start; i < range.start + range.count; i++) {
    doc.switchToPage(i);
    const footer = `NumLab AI Platform  •  Page ${i + 1} of ${range.count}`;
    doc.font('Helvetica').fontSize(8).fillColor('#9ca3af');
    const footerWidth = doc.widthOfString(footer);
    const usableWidth = doc.page.width - doc.page.margins.left - doc.page.margins.right;
    const footerY = doc.page.height - doc.page.margins.bottom / 2 - doc.currentLineHeight(true) / 2;
    // This is page decoration, not flowing body text. Supplying a wrapping
    // width here would re-enable the line wrapper below page.maxY() and create
    // another page, even with lineBreak:false. Center the measured line instead.
    doc.text(footer, doc.page.margins.left + (usableWidth - footerWidth) / 2, footerY, { lineBreak: false });
  }
  doc.switchToPage(range.start + range.count - 1);
  doc.x = bodyX;
  doc.y = bodyY;
}

/**
 * Draws a section header with an underline rule.
 */
function renderSectionHeading(doc, title, color) {
  doc
    .font('Helvetica-Bold')
    .fontSize(11)
    .fillColor(color)
    .text(title);

  doc
    .strokeColor('#e5e7eb')
    .lineWidth(1)
    .moveTo(doc.page.margins.left, doc.y + 2)
    .lineTo(doc.page.margins.left + (doc.page.width - doc.page.margins.left - doc.page.margins.right), doc.y + 2)
    .stroke();

  doc.moveDown(0.8);
}

/**
 * Formats camelCase object keys into human readable labels.
 */
function displayValue(value, limit) {
  const text = typeof value === 'object' ? JSON.stringify(value) : String(value ?? '');
  return text.length > limit ? text.slice(0, limit - 3) + '...' : text;
}

function formatKeyName(key) {
  const result = key.slice(0, 64).replace(/([A-Z])/g, ' $1');
  return result.charAt(0).toUpperCase() + result.slice(1);
}

/**
 * Ensures there is sufficient vertical space remaining on the page, or creates a new page.
 */
function checkPageSpace(doc, requiredSpace) {
  const bottomMargin = doc.page.margins.bottom;
  const availableSpace = doc.page.height - bottomMargin - doc.y;
  if (availableSpace < requiredSpace) {
    doc.addPage();
  }
}

/**
 * Renders iteration table data cleanly with column headers.
 */
function renderIterationTable(doc, iterations, pageWidth) {
  if (!iterations || iterations.length === 0) return;

  const sampleRow = iterations[0] ?? {};
  const rawKeys = Object.keys(sampleRow).filter((k) => !['formulaTemplate', 'substitution'].includes(k));
  const keys = rawKeys.slice(0, 6); // Max 6 columns for clean PDF fitting
  if (keys.length === 0) return;
  const colWidth = Math.floor(pageWidth / keys.length);

  // Table header
  const headerY = doc.y;
  doc
    .rect(doc.page.margins.left, headerY, pageWidth, 18)
    .fill('#e2e8f0');

  doc.font('Helvetica-Bold').fontSize(8).fillColor('#334155');
  keys.forEach((key, idx) => {
    doc.text(
      formatKeyName(key),
      doc.page.margins.left + idx * colWidth + 4,
      headerY + 5,
      { width: colWidth - 8, truncate: true }
    );
  });

  doc.y = headerY + 18;

  const displayRows = iterations.length <= 100 ? iterations : [...iterations.slice(0, 98), ...iterations.slice(-2)];
  displayRows.forEach((row, rowIdx) => {
    checkPageSpace(doc, 20);
    const rowY = doc.y;
    const isEven = rowIdx % 2 === 0;

    if (isEven) {
      doc
        .rect(doc.page.margins.left, rowY, pageWidth, 16)
        .fill('#f8fafc');
    }

    doc.font('Courier').fontSize(7.5).fillColor('#1e293b');
    keys.forEach((key, colIdx) => {
      const value = row?.[key];
      const cellVal = typeof value === 'number' && String(value).length > 11
        ? value.toExponential(5)
        : displayValue(value, 100);

      doc.text(
        cellVal,
        doc.page.margins.left + colIdx * colWidth + 4,
        rowY + 4,
        { width: colWidth - 8, truncate: true }
      );
    });

    doc.y = rowY + 16;
  });

  if (iterations.length > 100) {
    doc
      .font('Helvetica-Oblique')
      .fontSize(8)
      .fillColor('#64748b')
      .text(`${iterations.length - 100} intermediate rows omitted. The final recorded rows are shown above.`);
  }
}

/**
 * Draws a clean 2D line/scatter chart directly on the PDF using vector paths.
 */
function sampleChart(series, preserveGaps = false) {
  if (!Array.isArray(series)) return [];
  const stride = Math.max(1, Math.ceil((series.length - 1) / 499));
  const result = [];
  let gap = false;
  for (let index = 0; index < series.length; index++) {
    const point = series[index];
    if (!Number.isFinite(point?.x) || !Number.isFinite(point?.y)) {
      gap = true;
      continue;
    }
    if (index % stride === 0 || index === series.length - 1) {
      if (preserveGaps && gap && result.length) result.push(null);
      result.push(point);
      gap = false;
    }
  }
  return result;
}

function chartFraction(value, min, max) {
  if (max === min) return 0;
  if (Number.isFinite(max - min)) return (value - min) / (max - min);
  return (value / 2 - min / 2) / (max / 2 - min / 2);
}

function renderVectorChart(doc, graphData, pageWidth) {
  const points = sampleChart(Array.isArray(graphData) ? graphData : graphData?.sampledCurve, true);
  const scatterPoints = sampleChart(graphData?.originalPoints);
  const validPoints = points.filter(Boolean);
  if (validPoints.length < 2 && scatterPoints.length === 0) {
    doc.font('Helvetica').fontSize(9).fillColor('#6b7280').text('No plottable 2D coordinate points available.');
    return;
  }

  const chartHeight = 120;
  const chartWidth = Math.min(pageWidth, 420);
  const chartLeft = doc.page.margins.left + (pageWidth - chartWidth) / 2;
  const chartTop = doc.y;

  // Calculate coordinate domain & range
  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  for (const { x, y } of [...validPoints, ...scatterPoints]) {
    minX = Math.min(minX, x);
    maxX = Math.max(maxX, x);
    minY = Math.min(minY, y);
    maxY = Math.max(maxY, y);
  }

  // Draw chart background frame
  doc
    .rect(chartLeft, chartTop, chartWidth, chartHeight)
    .fillAndStroke('#f8fafc', '#cbd5e1');

  // Helper coordinate mapper
  const mapX = (x) => chartLeft + 25 + chartFraction(x, minX, maxX) * (chartWidth - 45);
  const mapY = (y) => chartTop + chartHeight - 20 - chartFraction(y, minY, maxY) * (chartHeight - 35);

  // Draw zero-axis lines if within range
  if (minY <= 0 && maxY >= 0) {
    const zeroY = mapY(0);
    doc
      .strokeColor('#e2e8f0')
      .lineWidth(0.8)
      .moveTo(chartLeft, zeroY)
      .lineTo(chartLeft + chartWidth, zeroY)
      .stroke();
  }

  if (validPoints.length >= 2) {
    doc.save();
    doc.strokeColor('#2563eb').lineWidth(1.5);
    let hasPrevious = false;
    for (const point of points) {
      if (!point) {
        hasPrevious = false;
        continue;
      }
      const x = mapX(point.x);
      const y = mapY(point.y);
      if (hasPrevious) doc.lineTo(x, y);
      else doc.moveTo(x, y);
      hasPrevious = true;
    }
    doc.stroke();
    doc.restore();
  }

  // Draw scatter points (original nodes)
  if (scatterPoints.length > 0) {
    scatterPoints.forEach((pt) => {
      doc
        .circle(mapX(pt.x), mapY(pt.y), 3)
        .fillAndStroke('#dc2626', '#991b1b');
    });
  }

  // Axis bounds labels
  doc
    .font('Helvetica')
    .fontSize(7)
    .fillColor('#64748b')
    .text(`X: [${minX.toFixed(2)}, ${maxX.toFixed(2)}]`, chartLeft + 5, chartTop + chartHeight - 12)
    .text(`Y: [${minY.toFixed(2)}, ${maxY.toFixed(2)}]`, chartLeft + chartWidth - 85, chartTop + 5);

  doc.y = chartTop + chartHeight + 10;
}

module.exports = {
  renderBasicTemplate,
};
