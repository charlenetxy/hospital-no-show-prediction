# Predicting Hospital Appointment Non-Attendance

A healthcare analytics project that predicts patient no-shows to support efficient clinical resource allocation and continuity of care under Singapore's Healthier SG initiative. Developed as part of a team coursework project where each member built and benchmarked an independent modelling pipeline, this repository contains my R implementation.

Tools: R (data.table, rpart, rpart.plot, caTools, glm2, pROC, ggplot2).

## Dataset
* Source: Public Medical Appointment No-Shows dataset ([Kaggle](https://www.kaggle.com/datasets/joniarroba/noshowappointments)), containing 110,527 appointments. This dataset includes key variables such as booking lead time, patient age, SMS reminder indicator, and patient profile attributes.
* As patient-level healthcare records in Singapore are confidential, this dataset was used as an empirical proxy, supported by literature showing comparable no-show drivers (such as booking lead time and socioeconomic barriers) in local outpatient settings.

## My Role & Contributions
* Developed my own feature selection, training, validation, and evaluation workflow in R, comparing Logistic Regression and CART decision trees.
* Wrote the data description and exploratory data analysis (EDA) sections of the group report.
* Presented the CART model findings.

## Methodology

### 1. Data Preparation & Feature Choices
* Our team's shared data cleaning and feature definitions involved removing invalid/duplicate entries, filtering out same-day walk-ins, and creating age/lead-time bands).
* I used booking lead time in days (`leaddays`) rather than binned intervals to preserve the granularity of the data.

### 2. Exploratory Data Analysis (EDA)
* Established baseline non-attendance rates across the dataset.
* Examined no-show trends across booking lead-time bands, patient age groups, and SMS reminder status.

![No-show rate by booking lead time](images/No_Show_by_Lead_Band.png)
*No-show rate by booking lead time. [No-show rate rises steadily with booking lead time, from 4.7% for same-day appointments to about 33% for bookings made 30 or more days ahead.]*

![No-show rate by age group](images/No_Show_by_Age_Group.png)
*No-show rate by age group. [Younger patients (under 40) miss appointments most often, at about 32-34%, while patients aged 60 and over miss the fewest, at about 20-22%.]*

### 3. Modelling & Evaluation
* Built a logistic regression model and a CART (decision tree) model.
* Evaluated using false negative rate (FNR). The project's goal was to predict no-shows for more efficient resource allocation and continuity of care, so the more costly error is a patient predicted to attend but does not.
* Split the data into training, validation and test sets. Trained on the training set, then used the validation set to choose the logistic regression classification threshold from the ROC curve using Youden's index (`coords(roc_log, "best", best.method = "youden")`). The chosen threshold was applied to the final test set.

## Results
| Model | Test Set FNR |
|---|---|
| Logistic Regression (Youden threshold) | 0.227 |
| CART | 0.232 |

![Decision tree for predicting no-shows](images/CART.png)
*CART model: patients are split on age and booking lead time only.*

* Logistic regression found booking lead time, SMS reminders and patient age to be strong predictors, whereas CART only split on age and lead time.
* SMS reminders seemed important in the logistic regression but were not used by CART. This is because reminders tend to be sent to patients with long lead times, who are already more likely to miss appointments. Hence, the effect of the reminder is mixed up with the effect of lead time (confounding). In CART, SMS reminders yielded negligible Gini impurity reduction, so the model did not split on it.
* Actionable Recommendations:
  * Risk-based outreach (from CART): patients at higher risk of missing an appointment could receive a confirmation phone call, which also allows for convenient rescheduling.
  * Targeted interventions (from logistic regression): patient characteristics such as alcoholism and scholarship status were associated with higher no-show rates, so barriers to attendance could be identified and patients offered more specialised support.

## Reflection
* Youden's Index maximizes $\text{Sensitivity} + \text{Specificity} - 1$, treating false positives and false negatives with equal cost. Since the project prioritises minimising FNR, future iterations could use cost-sensitive thresholding or precision-recall trade-off curves aligned with clinic overbooking capacity.
* While behavioural patterns align with published Singaporean outpatient studies, the model was trained on data based on Brazilian public health records. This would require recalibration on local hospital data before deployment.

## Files
* [Code (R script)](hospital_no_show_prediction.R) 
