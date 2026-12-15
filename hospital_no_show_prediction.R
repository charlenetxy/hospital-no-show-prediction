## =============================================================================
library(data.table)
library(rpart)
library(rpart.plot)
library(caTools)
library(glm2)
library(pROC) # For finding optimal threshold
library(ggplot2)

## =============================================================================

X <- fread("noshow_clean.csv")
X_filtered <- X[InAnalysis == 1 & ValidAge != 0 & LeadDays >= 0]

cols_to_remove <- c("PatientId", "AppointmentID", "AgeBand", "ScheduledDate", 
                    "AppointmentDate", "LeadBand", "ValidAge", "InAnalysis", 
                    "Neighbourhood")
dt <- X_filtered[, (cols_to_remove) := NULL]

cat_cols <- c("Gender", "Scholarship", "Hypertension", "Diabetes", 
              "Alcoholism", "Handicap", "SMS")
dt[, (cat_cols) := lapply(.SD, as.factor), .SDcols = cat_cols]
dt[, Attended := factor(Attended, levels = c(0, 1), 
                        labels = c("Did not attend", "Attended"))]

## =============================================================================
## Logistic Regression

## Splitting
set.seed(123)

train_split <- sample.split(dt$Attended, SplitRatio = 0.7)
train_data <- subset(dt, train_split == T)
temp_data <- subset(dt, train_split == F)

val_split <- sample.split(temp_data$Attended, SplitRatio = 0.5)
val_data <- subset(temp_data, val_split == T)  # 15% of total
test_data <- subset(temp_data, val_split == F) # 15% of total

# ------------------------------------------------------------------------------
## Logistic Regression 
logreg <- glm(Attended ~ . , family = binomial, data = train_data)
summary(logreg) # Remove Gender, Handicap

logreg1 <- glm(Attended ~ . - Gender - Handicap, 
               family = binomial, data = train_data)
summary(logreg1)

val_data[, prob_log := predict(logreg1, type = "response", newdata = val_data)]
val_data[, pred_log := factor(ifelse(prob_log > 0.5, "Attended", "Did not attend"), 
                               levels = c("Did not attend", "Attended"))]
table(Actual = val_data$Attended, Model = val_data$pred_log) # FNR = 0.285
# Predicts "Attended" for many "Did not attend", try adjusting threshold

# ------------------------------------------------------------------------------
# Optimal Threshold --- Using validation set
roc_log <- roc(val_data$Attended, val_data$prob_log) # Generate ROC curve
best_thresh_log <- coords(roc_log, "best", best.method = "youden")
best_thresh_log # Best threshold maximizing (Sensitivity + Specificity)
opt_cutoff_log <- best_thresh_log$threshold # Optimal threshold
opt_cutoff_log

# ------------------------------------------------------------------------------
# Testing
test_data[, prob_log := predict(logreg1, type = "response", newdata = test_data)]
test_data[, pred_log := factor(ifelse(prob_log > opt_cutoff_log, "Attended", "Did not attend"), 
                               levels = c("Did not attend", "Attended"))]
table(Actual = test_data$Attended, Model = test_data$pred_log) # FNR = 0.227

## =============================================================================
## CART

## Balancing data

## Splitting
set.seed(123)
train <- sample.split(dt$Attended, SplitRatio = 0.7)
train_data <- subset(dt, train == T)
test_data <- subset(dt, train == F)

# Separate attended and no-show appointments
trainbal_show <- train_data[Attended == "Attended"]
trainbal_notshow <- train_data[Attended == "Did not attend"]
# Randomly undersample attended appointments
trainbal_show_sample <- trainbal_show[sample(.N, nrow(trainbal_notshow))]
# Combine both groups
trainbal_data <- rbind(
  trainbal_show_sample,
  trainbal_notshow
)
# Shuffle rows
trainbal_data <- trainbal_data[sample(.N)]
# Check class distribution
table(trainbal_data$Attended)
prop.table(table(trainbal_data$Attended))

# ------------------------------------------------------------------------------
set.seed(123)
cart <- rpart(Attended ~ . , data = trainbal_data, method = "class", 
              control = rpart.control(cp = 0))
plotcp(cart)
cptab <- data.table(cart$cptable) # Store cp table 
cptab[, index := 1:nrow(cptab)] # Number the different prune triggers 
min_cp_index <- min(cptab[xerror == min(xerror), index])
errorcap <- cptab[min_cp_index, xerror + xstd]
optimal_cp_index <- min(cptab[xerror < errorcap, index])
# Dynamic selection for cp
if (optimal_cp_index == 1) {
  # If the root node is optimal, pick the CP of the first line
  cp.opt <- cptab[1, CP]
} else {
  # Otherwise, pick the geometric mean with the previous CP level
  cp.opt <- sqrt(cptab[index == optimal_cp_index, CP] * cptab[index == (optimal_cp_index - 1), CP])
}
cp.opt
cart1 <- prune(cart, cp = cp.opt)
rpart.plot(cart1)

test_data[, pred_cart := predict(cart1, type = "class", newdata = test_data)]
table(Actual = test_data$Attended, Model = test_data$pred_cart) # FNR = 0.232

## =============================================================================
## =============================================================================

# EDA Graphs

X <- fread("noshow_clean.csv")
X_filtered <- X[InAnalysis == 1 & ValidAge != 0 & LeadDays >= 0]

cols_to_remove <- c("PatientId", "AppointmentID", "ScheduledDate", 
                    "AppointmentDate", "ValidAge", "InAnalysis")
dt <- X_filtered[, (cols_to_remove) := NULL]

cat_cols <- c("Gender", "AgeBand", "Neighbourhood", "Scholarship", "Hypertension", 
              "Diabetes", "Alcoholism", "Handicap", "SMS", "LeadBand")
dt[, (cat_cols) := lapply(.SD, as.factor), .SDcols = cat_cols]
dt[, Attended := factor(Attended, levels = c(0, 1), 
                        labels = c("Did not attend", "Attended"))]

## Attendance Distribution ----
# Calculate summary counts and percentages directly from filtered data
noshow_summary <- dt[, .(Count = .N), by = Attended]
noshow_summary[, Pct := sprintf("%s (%.1f%%)", format(Count, big.mark=","), Count / sum(Count) * 100)]

ggplot(noshow_summary, aes(x = Attended, y = Count, fill = Attended)) +
  geom_col(width = 0.5) +
  geom_text(aes(label = Pct), vjust = -0.5, size = 4.5) +
  scale_y_continuous(labels = scales::comma, limits = c(0, max(noshow_summary$Count) * 1.15)) +
  labs(title = "Attendance Distribution", 
       x = NULL, 
       y = "Number of appointments") +
  theme_minimal() +
  theme(
    legend.position = "none",
    plot.title = element_text(face = "bold", size = 14),
    axis.text = element_text(size = 11)
  )

## No Shows by Lead Band ----
# Compute no-show rate (%) by LeadBand from dt
lead_summary <- dt[, .(
  Total = .N,
  NoShows = sum(Attended == "Did not attend"),
  Rate = round(sum(Attended == "Did not attend") / .N * 100, 1)
), by = LeadBand]

# Ensure correct order of LeadBand factor levels
lead_levels <- c("same-day", "1-3d", "4-7d", "8-14d", "15-30d", "30d+")
lead_summary[, LeadBand := factor(LeadBand, levels = lead_levels)]
setkey(lead_summary, LeadBand)
lead_summary[, N_label := paste0("n=", format(Total, big.mark=","))]

ggplot(lead_summary, aes(x = LeadBand, y = Rate)) +
  geom_col(fill = "#B84333", width = 0.7) +
  geom_text(aes(label = paste0(Rate, "%")), vjust = -0.5, size = 4) +
  geom_text(aes(label = N_label), vjust = 1.8, color = "white", size = 3.2) +
  scale_y_continuous(limits = c(0, max(lead_summary$Rate) * 1.2), labels = function(x) paste0(x, "%")) +
  labs(
    title = "No-Show Rate by Lead Band",
    x = "Days between booking and appointment",
    y = "No-Show Rate (%)"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    axis.text = element_text(size = 11)
  )

## No Shows by AgeBand ----
# Compute no-show rate (%) by AgeBand from dt
age_summary <- dt[, .(
  Total = .N,
  NoShows = sum(Attended == "Did not attend"),
  Rate = round(sum(Attended == "Did not attend") / .N * 100, 1)
), by = AgeBand]

# Ensure proper age band ordering
age_levels <- c("0-17", "18-39", "40-59", "60-74", "75+")
age_summary[, AgeBand := factor(AgeBand, levels = age_levels)]
setkey(age_summary, AgeBand)

ggplot(age_summary, aes(x = AgeBand, y = Rate)) +
  geom_col(fill = "#FA6868", width = 0.65) +
  geom_text(aes(label = paste0(Rate, "%")), vjust = -0.5, size = 4) +
  scale_y_continuous(limits = c(0, max(age_summary$Rate) * 1.2), labels = function(x) paste0(x, "%")) +
  labs(
    title = "No-Show Rate by Age Group",
    x = "Age Group",
    y = "No-Show Rate (%)"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    axis.text = element_text(size = 11)
  )

## SMS Impact & Lead Time ----
# Compute no-show rate (%) grouped by LeadBand and SMS status
sms_summary <- dt[LeadBand != "same-day", .(
  Rate = round(sum(Attended == "Did not attend") / .N * 100, 1)
), by = .(LeadBand, SMS)]

# Map numeric SMS factor to readable labels
sms_summary[, SMS_Status := factor(SMS, levels = c(0, 1), labels = c("No SMS", "SMS sent"))]
sms_summary[, LeadBand := factor(LeadBand, levels = c("1-3d", "4-7d", "8-14d", "15-30d", "30d+"))]

ggplot(sms_summary, aes(x = SMS_Status, y = Rate, fill = SMS_Status)) +
  geom_col(width = 0.6) +
  geom_text(aes(label = paste0(Rate, "%")), vjust = -0.5, size = 3.5) +
  facet_wrap(~ LeadBand, nrow = 1) +
  scale_fill_manual(values = c("No SMS" = "#A6A6A6", "SMS sent" = "#1F77B4")) +
  scale_y_continuous(limits = c(0, max(sms_summary$Rate) * 1.25), labels = function(x) paste0(x, "%")) +
  labs(
    title = "No-show rate by reminder status, faceted by booking lead time",
    x = NULL,
    y = "No-show rate",
    fill = "Reminder Status"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(face = "bold", size = 13),
    plot.subtitle = element_text(size = 10, color = "#555555"),
    strip.background = element_rect(fill = "#EFEFEF", color = NA),
    strip.text = element_text(face = "bold", size = 10),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    legend.position = "bottom"
  )