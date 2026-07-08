### Initial Writeup

App developed on Xcode where people can send token of love (some kind words to uplift and motivate each other) to each other based on their feelings. 
So the idea is- each person let the app know about their feeling by choosing from the provided options(eg. I feel good, I feel fantastic, I feel terrible, I feel down, I feel proud, I feel disappointed, I feel upset, I feel grateful, I feel Anxious, I feel Worried, I feel fearful, I feel hopeful and the list goes on). 
The app will generate 10 possible human feelings (both positive and negative) and provide them as options to choose from. 
There has to be an option that says “other”. If feeling other, the app will provide a text box to write down the specific feeling in 50 letters. 
The app will match someone (named Mira) who is feeling negative (needs motivation) with 10 users who have similar interest and are feeling positive (already motivated) and send them notification  to send Mira token on love. If there is no-one with shared interest with Mira is feeling positive at that moment, the app will randomly find 10 users who are feeling positive and notify them to send a token of love to Mira. In case no-one sends Mira any token of love, the app will generate a token of love as an anonymous user to motivate Mira. 
The receiver after receiving the notification from the app decide if they want to send a token of love or not. 
A receiver may receive no more than 10 notifications a day. 
For every token of love sent, a receiver gains a point which then added towards their badge. A new badge is received after gaining 10 points. 
The app send a celebratory notification to the user for every point gained and a bigger announcement for every badge achievement. the badge achievement is celebrated by all users. There is no limit on how many badges a user can gain. 
When creating the account for the first time the user may decide if they want to stay anonymous  or use their real name. The app requires them to use an email address or phone number or google, apple, or Facebook profile, a username and a password to create the account. The email address, phone number if used is hidden from other users, but others can see the username. 

Corner case- if everyone is feeling positive 
App should identify this and let users know that most or all users are feeling positive today

Corner case- if everyone is feeling negative
App should send a message by itself. Need to discuss more.

Corner case- there will be time constraints on response from user who are notified about sending a token.

Corner case- if more than one person responds to a token request, the app will choose both (maybe there will be a limit)

Corner case-

So we would need the following features: 
- games for users that’ll uplift their mode
- the first interface after logging in will ask the user to choose a feeling.
- People who are feeling positive can send a general message which can be stored and sent to people who need it at a later time.
- The sender will receive notification when their token reaches a user
1. The homepage starts with saying “How are you feeling” with options to select from
2. An inbox to receive token of love 
3. A notification bell icon to inform that others need your token of love/motivation, or you received a point/badge. Each point/badge earned by the user will be added to their profile and can be seen by other users.
4. When the account profile is created the user will be asked to provide their username an interests (eg: what you like, what you do not like, what is your hobby, what is your leisure like, what motivates you) that would be shared with others. 


    - [ ] 3-5 core features:
        1. How are you feeling? (Option to write about your feelings). The app takes it and shares with people all over the world so people can uplift each other.
        2. An inbox to receive token of love 
        3. An outbox to send token of love 
        4. A notification bell to inform you about the number of people you motivated/inspired/uplifted
