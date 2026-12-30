# Plot the random effects of a plan

Draws the random effects of a plan with base graphics on the current
device. The plot 'random_effects', the default, shows each grouping
factor of the ceiling with each term, the intercept first. It shows
whether rung 0 has a random effect of the term, or whether the ceiling
has one that rung 0 leaves out because the design cannot tell it apart
from the other parts of the model. Otherwise, it shows why the ceiling
has no random slope of the term. A term of one variable is then constant
within the groups, and an interaction has a variable that does not vary
within them. The plot 'ladder' shows the random effects that each rung
holds, correlated or uncorrelated, and, for each execution binding,
whether its engine can express the rung. A random effect is the same in
every rung whatever the order in which a rung writes the variables of
its term.

## Usage

``` r
plot_plan(plan, which = c("random_effects", "ladder"))
```

## Arguments

- plan:

  A plan, as
  [`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)
  accepts it.

- which:

  The plot to draw: 'random_effects', the default, or 'ladder'.

## Value

The cells of the plot, invisibly, as a data frame with one row for each
cell. Its columns are `factor` (the name of the grouping factor), `term`
(the name of the term, '(Intercept)' for the intercept), `state` and
`protected` (a logical column). For 'random_effects', the rows go
through the terms of each factor in turn, and `state` is 'rung_0',
'excluded', 'constant' or 'not_all_vary'. The list column `levels` holds
the number of groups of the factor as the plan records it, a number or,
for a count that the privacy filter suppressed, a list such as
`list(below = 10)`. For 'ladder', the rows go through the random effects
of each rung in turn, and `rung` is the rung, counted from 0. Each
`term` is named as the fixed term with the same variables is named, and
`state` is 'correlated', 'uncorrelated' or 'absent'.

## Details

Each cell is a box, set apart from its neighbours by a white gap and
labelled in words, so that no state is told by colour alone. In the plot
'random_effects', the label 'in rung 0' is white on blue, 'excluded'
black on vermillion, and 'constant', for a term of one variable, and
'not all vary', for an interaction, black on white. In the plot
'ladder', 'correlated' is white on blue and 'uncorrelated' black on
bluish green, and a random effect that the rung lacks leaves its box
white and empty. The rows of the engines, set apart by a gap, read 'yes'
or 'no'. Each colour reaches at least 3:1 contrast against white. A
thick black frame marks each box that holds a random effect that the
plan protects.

The legend explains the states that the plot draws. Its key for the
protected random effects is a blue box with the thick frame. Since only
their words tell white boxes apart, the keys for 'constant' and 'not all
vary' read those words, and the key for the engines reads 'yes'. The
legend stands on the right of the grid when it takes at most half the
width of the figure and leaves the labels of the boxes their full size,
and below the grid otherwise.

Each grouping factor is labelled with its grouping variables, joined by
':' without the backquotes of the formula. A factor of the ceiling also
shows its number of groups in short form, such as '12 groups', 'fewer
than 10 groups' or 'groups withheld'. Every text is ASCII, with each
other character of a name written as its code point, such as `<U+00E9>`.

The texts shrink to fit a small device. The labels in the boxes shrink
no further than 0.6 of the size of the text, and the other labels no
further than half of it. A long label of a row is wrapped after the name
of its grouping factor, and a long label of a column is wrapped before
its number of groups or rotated. A plan with many terms, factors or
rungs reads best on a large device.

Like
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md),
the plot reads the plan alone, never the data. It moves to the figure
region that it fills before it sets its margins, and it restores them on
exit. It can thus fill one panel of a layout, such as one set by
`par(mfrow = c(1, 2))` or
[`graphics::layout()`](https://rdrr.io/r/graphics/layout.html).

## Errors

The errors of
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md).
A `which` other than 'random_effects' or 'ladder' gives an ordinary
error, and so does a device or panel too small for the plot, such as one
of 2 by 2 inches. A device too small for the labels of the boxes at 0.6
of the size of the text gives a warning, and the labels are drawn at
that size.

## See also

Other plans:
[`describe_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/describe_plan.md),
[`design_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/design_plan.md),
[`preregistration_text()`](https://pablobernabeu.github.io/mixedcheck/r/reference/preregistration_text.md),
[`validate_plan()`](https://pablobernabeu.github.io/mixedcheck/r/reference/validate_plan.md)

## Examples

``` r
fixture <- pathology_zoo("Z05N")
plan <- design_plan(fixture$data, fixture$formula, fixture$declaration)
# Each plot returns its cells, which state in text what the figure shows.
cells <- plot_plan(plan)

cells
#>    factor levels        term  state protected
#> 1 subject     16 (Intercept) rung_0     FALSE
#> 2 subject     16        cond rung_0     FALSE
#> 3    item     12 (Intercept) rung_0     FALSE
#> 4    item     12        cond rung_0     FALSE
ladder <- plot_plan(plan, "ladder")

ladder
#>    rung  factor        term        state protected
#> 1     0 subject (Intercept)   correlated     FALSE
#> 2     0 subject        cond   correlated     FALSE
#> 3     0    item (Intercept)   correlated     FALSE
#> 4     0    item        cond   correlated     FALSE
#> 5     1 subject (Intercept) uncorrelated     FALSE
#> 6     1 subject        cond uncorrelated     FALSE
#> 7     1    item (Intercept)   correlated     FALSE
#> 8     1    item        cond   correlated     FALSE
#> 9     2 subject (Intercept) uncorrelated     FALSE
#> 10    2 subject        cond uncorrelated     FALSE
#> 11    2    item (Intercept) uncorrelated     FALSE
#> 12    2    item        cond uncorrelated     FALSE
#> 13    3 subject (Intercept) uncorrelated     FALSE
#> 14    3 subject        cond       absent     FALSE
#> 15    3    item (Intercept) uncorrelated     FALSE
#> 16    3    item        cond uncorrelated     FALSE
#> 17    4 subject (Intercept) uncorrelated     FALSE
#> 18    4 subject        cond       absent     FALSE
#> 19    4    item (Intercept) uncorrelated     FALSE
#> 20    4    item        cond       absent     FALSE
```
